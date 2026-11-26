//! UniFFI wrapper for the shared `elopli-session` worker.
//!
//! The session lives on a dedicated thread. Swift sends commands and reads
//! snapshots; blocking network calls never run on the app's main actor.

use std::collections::HashMap;
use std::sync::mpsc::{self, Receiver, RecvTimeoutError, Sender};
use std::sync::{Arc, Condvar, Mutex};
use std::thread::{self, JoinHandle};
use std::time::{Duration, Instant};

use elopli_core::{
	DiscoveredDevice, PowerOnBehavior, PulseConfig, PulseOutcome, SweepConfig, TransportMode,
	discover,
};
use elopli_session::{
	ClientOptions, Fetched, LinkKind, Session, SessionSnapshot, run_pulse, run_sweep,
};

use crate::{
	FfiAccessoryInfo, FfiDiscoveredDevice, FfiError, FfiLightState, FfiPowerOnSettings,
	FfiPulseOutcome,
};

const SHUTDOWN_GRACE: Duration = Duration::from_secs(5);

fn message(message: impl Into<String>) -> FfiError {
	FfiError::Message {
		message: message.into(),
	}
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, uniffi::Enum)]
pub enum FfiLinkKind {
	Card,
	Power,
	Brightness,
	Warmth,
}

impl From<LinkKind> for FfiLinkKind {
	fn from(kind: LinkKind) -> Self {
		match kind {
			LinkKind::Card => Self::Card,
			LinkKind::Power => Self::Power,
			LinkKind::Brightness => Self::Brightness,
			LinkKind::Warmth => Self::Warmth,
		}
	}
}

impl From<FfiLinkKind> for LinkKind {
	fn from(kind: FfiLinkKind) -> Self {
		match kind {
			FfiLinkKind::Card => Self::Card,
			FfiLinkKind::Power => Self::Power,
			FfiLinkKind::Brightness => Self::Brightness,
			FfiLinkKind::Warmth => Self::Warmth,
		}
	}
}

#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct FfiLinkTarget {
	pub device: String,
	pub kind: FfiLinkKind,
}

impl From<&elopli_session::LinkTarget> for FfiLinkTarget {
	fn from(target: &elopli_session::LinkTarget) -> Self {
		Self {
			device: target.device.clone(),
			kind: target.kind.into(),
		}
	}
}

#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct FfiLinkGroup {
	pub kind: FfiLinkKind,
	pub device_names: Vec<String>,
}

impl From<&elopli_session::LinkGroup> for FfiLinkGroup {
	fn from(group: &elopli_session::LinkGroup) -> Self {
		Self {
			kind: group.kind.into(),
			device_names: group.device_names.clone(),
		}
	}
}

impl From<FfiLinkGroup> for elopli_session::LinkGroup {
	fn from(group: FfiLinkGroup) -> Self {
		Self {
			kind: group.kind.into(),
			device_names: group.device_names,
		}
	}
}

#[derive(Debug, Clone, PartialEq, Eq, uniffi::Record)]
pub struct FfiLiveValue {
	pub name: String,
	pub value: u8,
}

#[derive(Debug, Clone, uniffi::Record)]
pub struct FfiSessionDevice {
	pub name: String,
	pub host: String,
	pub port: u16,
	pub title: String,
	pub subtitle: String,
	pub state: Option<FfiLightState>,
	pub info: Option<FfiAccessoryInfo>,
	pub power_on: Option<FfiPowerOnSettings>,
	pub error: Option<String>,
	pub effectively_on: bool,
	pub display_brightness: u8,
	pub display_warmth: u8,
}

impl From<&elopli_session::LightDevice> for FfiSessionDevice {
	fn from(device: &elopli_session::LightDevice) -> Self {
		Self {
			name: device.name.clone(),
			host: device.host.clone(),
			port: device.port,
			title: device.title().to_string(),
			subtitle: device.subtitle(),
			state: device.state.map(FfiLightState::from),
			info: device.info.clone().map(FfiAccessoryInfo::from),
			power_on: device.power_on.map(FfiPowerOnSettings::from),
			error: device.error.clone(),
			effectively_on: device.is_effectively_on(),
			display_brightness: device.display_brightness(),
			display_warmth: device.display_warmth(),
		}
	}
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, uniffi::Enum)]
pub enum FfiDiscoveryState {
	Added,
	Missing,
	New,
}

impl From<elopli_session::DiscoveryState> for FfiDiscoveryState {
	fn from(state: elopli_session::DiscoveryState) -> Self {
		match state {
			elopli_session::DiscoveryState::Added => Self::Added,
			elopli_session::DiscoveryState::Missing => Self::Missing,
			elopli_session::DiscoveryState::New => Self::New,
		}
	}
}

#[derive(Debug, Clone, uniffi::Record)]
pub struct FfiDiscoveryRow {
	pub id: String,
	pub name: String,
	pub detail: String,
	pub state: FfiDiscoveryState,
	pub needs_update: bool,
	pub discovered: Option<FfiDiscoveredDevice>,
}

impl From<&elopli_session::DiscoveryRow> for FfiDiscoveryRow {
	fn from(row: &elopli_session::DiscoveryRow) -> Self {
		Self {
			id: row.id.clone(),
			name: row.name.clone(),
			detail: row.detail.clone(),
			state: row.state.into(),
			needs_update: row.needs_update,
			discovered: row.discovered.clone().map(FfiDiscoveredDevice::from),
		}
	}
}

#[derive(Debug, Clone, uniffi::Record)]
pub struct FfiSessionSnapshot {
	pub revision: u64,
	pub config_path: String,
	pub devices: Vec<FfiSessionDevice>,
	pub groups: Vec<FfiLinkGroup>,
	pub pending_links: Vec<FfiLinkTarget>,
	pub pulsing: Vec<String>,
	pub live_brightness: Vec<FfiLiveValue>,
	pub live_warmth: Vec<FfiLiveValue>,
	pub discovered: Vec<FfiDiscoveredDevice>,
	pub discovery_rows: Vec<FfiDiscoveryRow>,
	pub error: Option<String>,
	pub refreshing: bool,
	pub scanning: bool,
}

impl FfiSessionSnapshot {
	fn from_snapshot(snapshot: &SessionSnapshot, revision: u64) -> Self {
		Self {
			revision,
			config_path: snapshot.config_path.display().to_string(),
			devices: snapshot
				.devices
				.iter()
				.map(FfiSessionDevice::from)
				.collect(),
			groups: snapshot.groups.iter().map(FfiLinkGroup::from).collect(),
			pending_links: snapshot
				.pending_links
				.iter()
				.map(FfiLinkTarget::from)
				.collect(),
			pulsing: snapshot.pulsing.iter().cloned().collect(),
			live_brightness: snapshot
				.live_brightness
				.iter()
				.map(|(name, value)| FfiLiveValue {
					name: name.clone(),
					value: *value,
				})
				.collect(),
			live_warmth: snapshot
				.live_warmth
				.iter()
				.map(|(name, value)| FfiLiveValue {
					name: name.clone(),
					value: *value,
				})
				.collect(),
			discovered: snapshot
				.discovered
				.iter()
				.cloned()
				.map(FfiDiscoveredDevice::from)
				.collect(),
			discovery_rows: snapshot
				.discovery_rows
				.iter()
				.map(FfiDiscoveryRow::from)
				.collect(),
			error: snapshot.error.clone(),
			refreshing: snapshot.refreshing,
			scanning: snapshot.scanning,
		}
	}
}

fn fallback_snapshot() -> FfiSessionSnapshot {
	FfiSessionSnapshot {
		revision: 0,
		config_path: String::new(),
		devices: Vec::new(),
		groups: Vec::new(),
		pending_links: Vec::new(),
		pulsing: Vec::new(),
		live_brightness: Vec::new(),
		live_warmth: Vec::new(),
		discovered: Vec::new(),
		discovery_rows: Vec::new(),
		error: Some("the session snapshot could not be read".into()),
		refreshing: false,
		scanning: false,
	}
}

#[derive(Debug, Clone, uniffi::Record)]
pub struct FfiAnimationResult {
	pub name: String,
	pub outcome: Option<FfiPulseOutcome>,
	pub error: Option<String>,
}

fn to_discovered(device: FfiDiscoveredDevice) -> Result<DiscoveredDevice, FfiError> {
	let address = match device.address {
		Some(value) => Some(
			value
				.parse::<std::net::Ipv4Addr>()
				.map_err(|_| message("no IPv4 address was advertised"))?,
		),
		None => None,
	};
	Ok(DiscoveredDevice {
		instance: device.name,
		hostname: device.host,
		address,
		port: device.port,
		product: device.product,
		board_type: device.board_type,
		model: device.model,
	})
}

enum Command {
	Refresh {
		reply: Sender<()>,
	},
	SetOn {
		name: String,
		on: bool,
		reply: Sender<()>,
	},
	SetAllOn {
		on: bool,
		reply: Sender<()>,
	},
	SetBrightness {
		name: String,
		value: u8,
		reply: Sender<()>,
	},
	SetWarmth {
		name: String,
		value: u8,
		reply: Sender<()>,
	},
	SetKelvin {
		name: String,
		value: u16,
		reply: Sender<()>,
	},
	QueueBrightness {
		name: String,
		value: u8,
	},
	QueueWarmth {
		name: String,
		value: u8,
	},
	Rename {
		name: String,
		new_name: String,
		reply: Sender<()>,
	},
	SetPowerOn {
		name: String,
		behavior: PowerOnBehavior,
		brightness: Option<u8>,
		temperature: Option<u16>,
		reply: Sender<()>,
	},
	Identify {
		name: String,
		reply: Sender<()>,
	},
	Pulse {
		names: Vec<String>,
		config: PulseConfig,
		reply: Sender<Vec<FfiAnimationResult>>,
	},
	Sweep {
		names: Vec<String>,
		config: SweepConfig,
		reply: Sender<Vec<FfiAnimationResult>>,
	},
	CancelAnimations {
		names: Vec<String>,
	},
	CancelAllAnimations,
	Scan {
		timeout: Duration,
		reply: Sender<()>,
	},
	AddDiscovered {
		device: DiscoveredDevice,
		reply: Sender<()>,
	},
	UpdateDiscovered {
		device: DiscoveredDevice,
		reply: Sender<()>,
	},
	Move {
		name: String,
		onto: String,
	},
	ToggleLink {
		name: String,
		kind: LinkKind,
	},
	ImportLinks {
		groups: Vec<FfiLinkGroup>,
		reply: Sender<()>,
	},
	CommitLinks,
	ClearPendingLinks,
	ClearError,
	Shutdown,
}

enum MessageOrCommand {
	Command(Command),
	AnimationDone {
		batch: u64,
		index: usize,
		name: String,
		result: elopli_core::Result<PulseOutcome>,
	},
	ScanDone {
		result: elopli_core::Result<Vec<DiscoveredDevice>>,
		reply: Sender<()>,
	},
	RefreshDone {
		revisions: HashMap<String, u64>,
		fetched: Vec<Fetched>,
		reply: Option<Sender<()>>,
	},
}

struct AnimationBatch {
	remaining: usize,
	results: Vec<Option<FfiAnimationResult>>,
	reply: Sender<Vec<FfiAnimationResult>>,
}

#[derive(uniffi::Object)]
pub struct FfiSession {
	sender: Sender<MessageOrCommand>,
	snapshot: Arc<Mutex<FfiSessionSnapshot>>,
	revision: Arc<(Mutex<u64>, Condvar)>,
	join: Mutex<Option<JoinHandle<()>>>,
}

#[uniffi::export]
impl FfiSession {
	#[uniffi::constructor]
	pub fn load(path: Option<String>) -> Result<Arc<Self>, FfiError> {
		let session =
			Session::load(path.map(std::path::PathBuf::from))?.with_options(ClientOptions {
				transport: TransportMode::Auto,
				..ClientOptions::default()
			});
		let initial = FfiSessionSnapshot::from_snapshot(&session.snapshot(), 0);
		let snapshot = Arc::new(Mutex::new(initial));
		let revision = Arc::new((Mutex::new(0u64), Condvar::new()));
		let (sender, receiver) = mpsc::channel();
		let worker_sender = sender.clone();
		let worker_snapshot = Arc::clone(&snapshot);
		let worker_revision = Arc::clone(&revision);
		let join = thread::spawn(move || {
			run(
				session,
				receiver,
				worker_sender,
				worker_snapshot,
				worker_revision,
			);
		});
		Ok(Arc::new(Self {
			sender,
			snapshot,
			revision,
			join: Mutex::new(Some(join)),
		}))
	}

	pub fn snapshot(&self) -> FfiSessionSnapshot {
		self.snapshot
			.lock()
			.map(|snapshot| snapshot.clone())
			.unwrap_or_else(|_| fallback_snapshot())
	}

	/// Block until the session publishes a snapshot newer than `after`, or the
	/// timeout expires. The current snapshot is returned either way.
	pub fn wait_for_snapshot(&self, after: u64, timeout_ms: u32) -> FfiSessionSnapshot {
		let deadline = Instant::now() + Duration::from_millis(u64::from(timeout_ms));
		let (lock, ready) = &*self.revision;
		if let Ok(mut revision) = lock.lock() {
			while *revision <= after {
				let now = Instant::now();
				if now >= deadline {
					break;
				}
				match ready.wait_timeout(revision, deadline - now) {
					Ok((next, _)) => revision = next,
					Err(_) => break,
				}
			}
		}
		self.snapshot()
	}

	pub fn refresh(&self) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::Refresh { reply })
	}

	pub fn set_on(&self, name: String, on: bool) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::SetOn { name, on, reply })
	}

	pub fn set_all_on(&self, on: bool) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::SetAllOn { on, reply })
	}

	pub fn set_brightness(&self, name: String, value: u8) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::SetBrightness { name, value, reply })
	}

	pub fn set_warmth(&self, name: String, value: u8) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::SetWarmth { name, value, reply })
	}

	pub fn set_kelvin(&self, name: String, value: u16) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::SetKelvin { name, value, reply })
	}

	pub fn queue_brightness(&self, name: String, value: u8) -> Result<(), FfiError> {
		self.send(Command::QueueBrightness { name, value })
	}

	pub fn queue_warmth(&self, name: String, value: u8) -> Result<(), FfiError> {
		self.send(Command::QueueWarmth { name, value })
	}

	pub fn rename(&self, name: String, new_name: String) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::Rename {
			name,
			new_name,
			reply,
		})
	}

	pub fn set_power_on(
		&self,
		name: String,
		behavior: u8,
		brightness: Option<u8>,
		temperature: Option<u16>,
	) -> Result<FfiSessionSnapshot, FfiError> {
		let behavior = PowerOnBehavior::from_u8(behavior)
			.ok_or_else(|| message(format!("unknown power-on behaviour: {behavior}")))?;
		self.wait(|reply| Command::SetPowerOn {
			name,
			behavior,
			brightness,
			temperature,
			reply,
		})
	}

	pub fn identify(&self, name: String) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::Identify { name, reply })
	}

	pub fn pulse(
		&self,
		names: Vec<String>,
		count: u32,
		duration_ms: u32,
		value: u8,
		low: u8,
	) -> Result<Vec<FfiAnimationResult>, FfiError> {
		let config = PulseConfig {
			count,
			duration_ms,
			value,
			low,
		};
		let (sender, receiver) = mpsc::channel();
		self.send(Command::Pulse {
			names,
			config,
			reply: sender,
		})?;
		receiver
			.recv()
			.map_err(|_| message("the session worker did not finish the animation"))
	}

	pub fn sweep(
		&self,
		names: Vec<String>,
		count: u32,
		duration_ms: u32,
		brightness: Option<u8>,
	) -> Result<Vec<FfiAnimationResult>, FfiError> {
		let config = SweepConfig {
			count,
			duration_ms,
			brightness,
		};
		let (sender, receiver) = mpsc::channel();
		self.send(Command::Sweep {
			names,
			config,
			reply: sender,
		})?;
		receiver
			.recv()
			.map_err(|_| message("the session worker did not finish the animation"))
	}

	pub fn cancel_animations(&self, names: Vec<String>) -> Result<(), FfiError> {
		self.send(Command::CancelAnimations { names })
	}

	pub fn cancel_all_animations(&self) -> Result<(), FfiError> {
		self.send(Command::CancelAllAnimations)
	}

	pub fn scan(&self, timeout_seconds: f64) -> Result<FfiSessionSnapshot, FfiError> {
		if timeout_seconds <= 0.0 || !timeout_seconds.is_finite() || timeout_seconds > 3600.0 {
			return Err(message("timeout must be between 0 and 3600 seconds"));
		}
		let timeout = Duration::try_from_secs_f64(timeout_seconds)
			.map_err(|_| message("timeout is out of range"))?;
		self.wait(|reply| Command::Scan { timeout, reply })
	}

	pub fn add_discovered(
		&self,
		device: FfiDiscoveredDevice,
	) -> Result<FfiSessionSnapshot, FfiError> {
		let device = to_discovered(device)?;
		self.wait(|reply| Command::AddDiscovered { device, reply })
	}

	pub fn update_discovered(
		&self,
		device: FfiDiscoveredDevice,
	) -> Result<FfiSessionSnapshot, FfiError> {
		let device = to_discovered(device)?;
		self.wait(|reply| Command::UpdateDiscovered { device, reply })
	}

	pub fn move_device(&self, name: String, onto: String) -> Result<(), FfiError> {
		self.send(Command::Move { name, onto })
	}

	pub fn toggle_link(&self, name: String, kind: FfiLinkKind) -> Result<(), FfiError> {
		self.send(Command::ToggleLink {
			name,
			kind: kind.into(),
		})
	}

	pub fn import_links(&self, groups: Vec<FfiLinkGroup>) -> Result<FfiSessionSnapshot, FfiError> {
		self.wait(|reply| Command::ImportLinks { groups, reply })
	}

	pub fn commit_links(&self) -> Result<(), FfiError> {
		self.send(Command::CommitLinks)
	}

	pub fn clear_pending_links(&self) -> Result<(), FfiError> {
		self.send(Command::ClearPendingLinks)
	}

	pub fn clear_error(&self) -> Result<(), FfiError> {
		self.send(Command::ClearError)
	}
}

impl FfiSession {
	fn send(&self, command: Command) -> Result<(), FfiError> {
		self.sender
			.send(MessageOrCommand::Command(command))
			.map_err(|_| message("the session worker has stopped"))
	}

	fn wait(
		&self,
		command: impl FnOnce(Sender<()>) -> Command,
	) -> Result<FfiSessionSnapshot, FfiError> {
		let before = self.snapshot().revision;
		let (sender, receiver) = mpsc::channel();
		self.send(command(sender))?;
		receiver
			.recv()
			.map_err(|_| message("the session worker did not reply"))?;
		Ok(self.wait_for_snapshot(before, 2_000))
	}
}

impl Drop for FfiSession {
	fn drop(&mut self) {
		let _ = self
			.sender
			.send(MessageOrCommand::Command(Command::Shutdown));
		if let Ok(mut join) = self.join.lock()
			&& let Some(join) = join.take()
		{
			let _ = join.join();
		}
	}
}

fn run(
	mut session: Session,
	receiver: Receiver<MessageOrCommand>,
	sender: Sender<MessageOrCommand>,
	snapshot: Arc<Mutex<FfiSessionSnapshot>>,
	revision: Arc<(Mutex<u64>, Condvar)>,
) {
	let mut batches: HashMap<u64, AnimationBatch> = HashMap::new();
	let mut next_batch = 0u64;
	spawn_refresh(&mut session, &sender, None);
	let mut dirty = true;

	loop {
		let timeout = if session.has_pending_slider_writes() {
			Duration::from_millis(25)
		} else {
			Duration::from_millis(100)
		};
		match receiver.recv_timeout(timeout) {
			Ok(MessageOrCommand::Command(Command::Shutdown)) => {
				session.cancel_all_animations();
				let deadline = Instant::now() + SHUTDOWN_GRACE;
				while !batches.is_empty() && Instant::now() < deadline {
					if let Ok(MessageOrCommand::AnimationDone {
						batch,
						index,
						name,
						result,
					}) = receiver.recv_timeout(Duration::from_millis(100))
					{
						finish_animation(&mut session, &mut batches, batch, index, name, result);
					}
				}
				publish(&session, &snapshot, &revision);
				break;
			}
			Ok(MessageOrCommand::Command(command)) => {
				handle(
					command,
					&mut session,
					&sender,
					&mut batches,
					&mut next_batch,
				);
				dirty = true;
			}
			Ok(MessageOrCommand::AnimationDone {
				batch,
				index,
				name,
				result,
			}) => {
				finish_animation(&mut session, &mut batches, batch, index, name, result);
				dirty = true;
			}
			Ok(MessageOrCommand::ScanDone { result, reply }) => {
				session.finish_scan(&result);
				let _ = reply.send(());
				dirty = true;
			}
			Ok(MessageOrCommand::RefreshDone {
				revisions,
				fetched,
				reply,
			}) => {
				session.finish_refresh(&revisions, fetched);
				if let Some(reply) = reply {
					let _ = reply.send(());
				}
				dirty = true;
			}
			Err(RecvTimeoutError::Timeout) => {}
			Err(RecvTimeoutError::Disconnected) => break,
		}

		let mut wrote_slider = false;
		while let Some((key, value)) = session.next_slider_write(Instant::now()) {
			session.write_slider(&key, value);
			wrote_slider = true;
		}
		if session.clear_stale_live(Instant::now()) {
			dirty = true;
		}
		if wrote_slider {
			dirty = true;
		}
		if dirty {
			publish(&session, &snapshot, &revision);
			dirty = false;
		}
	}
}

fn handle(
	command: Command,
	session: &mut Session,
	sender: &Sender<MessageOrCommand>,
	batches: &mut HashMap<u64, AnimationBatch>,
	next_batch: &mut u64,
) {
	match command {
		Command::Refresh { reply } => {
			session.clear_error();
			spawn_refresh(session, sender, Some(reply));
		}
		Command::SetOn { name, on, reply } => {
			let _ = session.set_on(&name, on);
			let _ = reply.send(());
		}
		Command::SetAllOn { on, reply } => {
			let _ = session.set_all_on(on);
			let _ = reply.send(());
		}
		Command::SetBrightness { name, value, reply } => {
			let _ = session.set_brightness(&name, value);
			let _ = reply.send(());
		}
		Command::SetWarmth { name, value, reply } => {
			let _ = session.set_warmth(&name, value);
			let _ = reply.send(());
		}
		Command::SetKelvin { name, value, reply } => {
			let _ = session.set_kelvin(&name, value);
			let _ = reply.send(());
		}
		Command::QueueBrightness { name, value } => session.queue_brightness(&name, value),
		Command::QueueWarmth { name, value } => session.queue_warmth(&name, value),
		Command::Rename {
			name,
			new_name,
			reply,
		} => {
			if let Err(error) = session.rename(&name, &new_name) {
				session.set_error(error.to_string());
			}
			let _ = reply.send(());
		}
		Command::SetPowerOn {
			name,
			behavior,
			brightness,
			temperature,
			reply,
		} => {
			if let Err(error) = session.set_power_on(&name, behavior, brightness, temperature) {
				session.set_error(error.to_string());
			}
			let _ = reply.send(());
		}
		Command::Identify { name, reply } => {
			let _ = session.identify(&name);
			let _ = reply.send(());
		}
		Command::Pulse {
			names,
			config,
			reply,
		} => {
			spawn_animation(
				session,
				sender,
				batches,
				next_batch,
				names,
				AnimationKind::Pulse(config),
				reply,
			);
		}
		Command::Sweep {
			names,
			config,
			reply,
		} => {
			spawn_animation(
				session,
				sender,
				batches,
				next_batch,
				names,
				AnimationKind::Sweep(config),
				reply,
			);
		}
		Command::CancelAnimations { names } => session.cancel_animations(&names),
		Command::CancelAllAnimations => session.cancel_all_animations(),
		Command::Scan { timeout, reply } => {
			if session.begin_scan() {
				let sender = sender.clone();
				thread::spawn(move || {
					let result = discover(timeout);
					let _ = sender.send(MessageOrCommand::ScanDone { result, reply });
				});
			} else {
				let _ = reply.send(());
			}
		}
		Command::AddDiscovered { device, reply } => {
			if let Err(error) = session.add_discovered(&device) {
				session.set_error(error.to_string());
			}
			let _ = reply.send(());
			spawn_refresh(session, sender, None);
		}
		Command::UpdateDiscovered { device, reply } => {
			if let Err(error) = session.update_discovered(&device) {
				session.set_error(error.to_string());
			}
			let _ = reply.send(());
			spawn_refresh(session, sender, None);
		}
		Command::Move { name, onto } => {
			let _ = session.move_device(&name, &onto);
		}
		Command::ToggleLink { name, kind } => {
			if let Err(error) = session.toggle_link(&name, kind) {
				session.set_error(error.to_string());
			}
		}
		Command::ImportLinks { groups, reply } => {
			let groups = groups.into_iter().map(Into::into).collect();
			if let Err(error) = session.import_links(groups) {
				session.set_error(error.to_string());
			}
			let _ = reply.send(());
		}
		Command::CommitLinks => {
			if let Err(error) = session.commit_links() {
				session.set_error(error.to_string());
			}
		}
		Command::ClearPendingLinks => session.clear_pending_links(),
		Command::ClearError => session.clear_error(),
		Command::Shutdown => {}
	}
}

#[derive(Clone, Copy)]
enum AnimationKind {
	Pulse(PulseConfig),
	Sweep(SweepConfig),
}

fn spawn_animation(
	session: &mut Session,
	sender: &Sender<MessageOrCommand>,
	batches: &mut HashMap<u64, AnimationBatch>,
	next_batch: &mut u64,
	names: Vec<String>,
	kind: AnimationKind,
	reply: Sender<Vec<FfiAnimationResult>>,
) {
	let targets = session.begin_animation(&names);
	if targets.is_empty() {
		let _ = reply.send(Vec::new());
		return;
	}
	let batch = *next_batch;
	*next_batch += 1;
	let count = targets.len();
	let options = session.options();
	for (index, target) in targets.into_iter().enumerate() {
		let sender = sender.clone();
		thread::spawn(move || {
			let result = match kind {
				AnimationKind::Pulse(config) => run_pulse(&target, config, options),
				AnimationKind::Sweep(config) => run_sweep(&target, config, options),
			};
			let name = target.name;
			let _ = sender.send(MessageOrCommand::AnimationDone {
				batch,
				index,
				name,
				result,
			});
		});
	}
	batches.insert(
		batch,
		AnimationBatch {
			remaining: count,
			results: (0..count).map(|_| None).collect(),
			reply,
		},
	);
}

fn finish_animation(
	session: &mut Session,
	batches: &mut HashMap<u64, AnimationBatch>,
	batch: u64,
	index: usize,
	name: String,
	result: elopli_core::Result<PulseOutcome>,
) {
	let outcome = match &result {
		Ok(outcome) => Some(outcome.clone().into()),
		Err(_) => None,
	};
	let error = match &result {
		Ok(_) => None,
		Err(error) => Some(error.to_string()),
	};
	session.finish_animation(&name, result);
	let Some(entry) = batches.get_mut(&batch) else {
		return;
	};
	if let Some(slot) = entry.results.get_mut(index) {
		*slot = Some(FfiAnimationResult {
			name,
			outcome,
			error,
		});
	}
	entry.remaining = entry.remaining.saturating_sub(1);
	if entry.remaining > 0 {
		return;
	}
	let Some(entry) = batches.remove(&batch) else {
		return;
	};
	let results = entry.results.into_iter().flatten().collect::<Vec<_>>();
	let _ = entry.reply.send(results);
}

fn spawn_refresh(
	session: &mut Session,
	sender: &Sender<MessageOrCommand>,
	reply: Option<Sender<()>>,
) {
	let Some(plan) = session.begin_refresh() else {
		if let Some(reply) = reply {
			let _ = reply.send(());
		}
		return;
	};
	let revisions = plan.revisions().clone();
	let sender = sender.clone();
	thread::spawn(move || {
		let fetched = plan.execute();
		let _ = sender.send(MessageOrCommand::RefreshDone {
			revisions,
			fetched,
			reply,
		});
	});
}

fn publish(
	session: &Session,
	snapshot: &Arc<Mutex<FfiSessionSnapshot>>,
	revision: &Arc<(Mutex<u64>, Condvar)>,
) {
	let (lock, ready) = &**revision;
	let Ok(mut current_revision) = lock.lock() else {
		return;
	};
	let next = *current_revision + 1;
	if let Ok(mut current) = snapshot.lock() {
		*current = FfiSessionSnapshot::from_snapshot(&session.snapshot(), next);
	}
	*current_revision = next;
	ready.notify_all();
}

#[cfg(test)]
mod tests {
	use super::*;

	fn temp_config() -> std::path::PathBuf {
		let directory = std::env::temp_dir().join(format!(
			"elopli-ffi-session-{}-{}",
			std::process::id(),
			std::time::SystemTime::now()
				.duration_since(std::time::UNIX_EPOCH)
				.map(|duration| duration.as_nanos())
				.unwrap_or_default()
		));
		std::fs::create_dir_all(&directory).unwrap();
		let path = directory.join("devices.json");
		std::fs::write(&path, "{\"devices\":[]}\n").unwrap();
		path
	}

	#[test]
	fn the_worker_publishes_an_initial_refresh() {
		let path = temp_config();
		let session = FfiSession::load(Some(path.display().to_string())).unwrap();
		let initial = session.snapshot();
		let snapshot = session.wait_for_snapshot(initial.revision, 2_000);
		assert!(snapshot.revision > initial.revision);
		assert!(snapshot.config_path.ends_with("devices.json"));
		assert!(!snapshot.refreshing);
		assert!(snapshot.devices.is_empty());
	}

	#[test]
	fn imported_links_appear_in_the_published_snapshot() {
		let path = temp_config();
		let session = FfiSession::load(Some(path.display().to_string())).unwrap();
		let group = FfiLinkGroup {
			kind: FfiLinkKind::Card,
			device_names: vec!["Left".to_string(), "Right".to_string()],
		};
		let snapshot = session.import_links(vec![group.clone()]).unwrap();
		assert_eq!(snapshot.groups, vec![group]);
	}
}
