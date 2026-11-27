//! Platform-free session state shared by the native Elopli apps.
//!
//! The session owns the device registry, the link graph, live slider values,
//! refresh revisions, automatic discovery, and animation state. It performs network
//! calls through `elopli-core` and leaves threading and presentation to the UI.
//!
//! A UI should keep a `Session` on one worker thread, publish
//! [`SessionSnapshot`] values to its render thread, and send commands back to
//! the worker. Animations and scans can run on child threads so the worker
//! stays responsive.

pub mod link;
pub mod session;
pub mod slider;

pub use link::{LinkGraph, LinkGroup, LinkKind, LinkTarget};
pub use session::{
	DeviceTarget, Fetched, RefreshPlan, Session, SessionSnapshot, cancel_target, run_pulse,
	run_sweep,
};
pub use slider::{SLIDER_WRITE_INTERVAL, SliderKey, SliderQueue};

use std::time::Duration;

use elopli_core::{AccessoryInfo, LightState, PowerOnSettings, TransportMode};

/// How long a refresh request may take before it fails.
pub const DEFAULT_TIMEOUT: Duration = Duration::from_secs(3);
/// How many times a refresh request retries.
pub const DEFAULT_RETRIES: u32 = 2;
/// How often the apps refresh device state while the panel is open.
pub const REFRESH_INTERVAL: Duration = Duration::from_secs(5);
/// Quiet period between scans. A browse spends up to 3 seconds listening, so
/// this keeps start-to-start scans close to the normal refresh interval.
pub const SCAN_COOLDOWN: Duration = Duration::from_secs(2);
/// How long a manual scan keeps repeating.
pub const SCAN_WINDOW_DURATION: Duration = Duration::from_secs(120);
/// How long live slider values stay visible after the last drag event.
pub const LIVE_CLEAR_DELAY: Duration = Duration::from_millis(250);

/// Network settings for the UI session. Native transport is the default so
/// animations always reuse a persistent connection and no console can flash.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ClientOptions {
	pub timeout: Duration,
	pub retries: u32,
	pub transport: TransportMode,
}

impl Default for ClientOptions {
	fn default() -> Self {
		Self {
			timeout: DEFAULT_TIMEOUT,
			retries: DEFAULT_RETRIES,
			transport: TransportMode::Native,
		}
	}
}

/// One light as the UI renders it.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct LightDevice {
	pub name: String,
	pub host: String,
	pub port: u16,
	pub state: Option<LightState>,
	pub info: Option<AccessoryInfo>,
	pub power_on: Option<PowerOnSettings>,
	pub error: Option<String>,
}

impl LightDevice {
	pub fn new(name: impl Into<String>, host: impl Into<String>, port: u16) -> Self {
		Self {
			name: name.into(),
			host: host.into(),
			port,
			state: None,
			info: None,
			power_on: None,
			error: None,
		}
	}

	pub fn is_effectively_on(&self) -> bool {
		self.state
			.is_some_and(|state| state.on && state.brightness >= 2)
	}

	/// The brightness a slider shows. The light is physically off below 2%,
	/// but the slider keeps its last visible value.
	pub fn display_brightness(&self) -> u8 {
		self.state
			.map_or(50, |state| state.brightness.clamp(2, 100))
	}

	pub fn display_warmth(&self) -> u8 {
		self.state.map_or(50, |state| state.warmth())
	}

	/// The card title: the light's custom display name when set, otherwise
	/// the local registry name.
	pub fn title(&self) -> &str {
		self.info
			.as_ref()
			.map(|info| info.display_name.trim())
			.filter(|name| !name.is_empty())
			.unwrap_or(&self.name)
	}

	/// The card subtitle: the product name, then the host.
	pub fn subtitle(&self) -> String {
		let product = self
			.info
			.as_ref()
			.map(|info| info.product_name.trim())
			.filter(|name| !name.is_empty());
		product.map_or_else(|| self.host.clone(), str::to_string)
	}

	/// The WiFi tooltip: SSID, band, signal, then the saved IP address.
	pub fn wifi_tooltip(&self) -> String {
		if let Some(error) = &self.error {
			return format!(
				"{error} · {} · power-cycle the light, wait for it to reconnect, then refresh.",
				self.host
			);
		}
		let Some(wifi) = self.info.as_ref().and_then(|info| info.wifi.as_ref()) else {
			return format!("WiFi details unavailable · {}", self.host);
		};
		let frequency = match wifi.frequency_mhz {
			0 => "unknown".to_string(),
			mhz if mhz < 3000 => "2.4 GHz".to_string(),
			mhz if mhz < 5925 => "5 GHz".to_string(),
			_ => "6 GHz".to_string(),
		};
		format!(
			"{} · {} · {} dBm ({}) · {}",
			wifi.ssid,
			frequency,
			wifi.rssi,
			wifi.quality(),
			self.host
		)
	}

	/// The hardware tooltip: firmware, then the serial number. The serial is
	/// shown only on demand and is never persisted or logged.
	pub fn hardware_tooltip(&self) -> String {
		let Some(info) = &self.info else {
			return "Hardware details unavailable".to_string();
		};
		let mut parts = Vec::new();
		let firmware = info.firmware();
		if !firmware.trim().is_empty() {
			parts.push(firmware);
		}
		let serial = info.serial_number.as_str().trim();
		if !serial.is_empty() {
			parts.push(serial.to_string());
		}
		if parts.is_empty() {
			"Hardware details unavailable".to_string()
		} else {
			parts.join(" · ")
		}
	}
}
