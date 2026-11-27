# Prompt companion — tooltips, menu icon, and discovery

Plan: [1795737406059-tooltips-menu-icon-discovery.md](1795737406059-tooltips-menu-icon-discovery.md)

Harness: OpenCode
Model: DeepSeek V4.1 Flash

## Original prompt

First task:

Tooltip for wifi can drop `address: `, it should just be:
wifi name - wifi frequency - wifi signal - ip address

Tooltip for light hardware, it should just be:
firmware version - serial number

Apply change to all platforms.


Next task:

For macos, change the menubar/systray icon to be our app icon by default. However, have that toggleable via a app menubar item for "Monochrome Icon" which when checked goes back to the current monochrome icon. Other platforms are fine with their current app icons in the menubar/systray.


Next task:

Remove the discover sheet on all platforms. It is unnecessary:
- if a known light is found, nothing changes
- if a known light is not found, we already have a suitable error, bubt add "Remove" as the solo light menu item
- if a new light is found, add it to the bottom of the list, sorted by name, it now becomes a known light
- when the app has no lights, it should check for new lights at the normal refresh interval
- if the app has lights, it can check every minute or when the scan for new devices button is clicked, which will do the normal refresh interval for 120 seconds

does that scan devices interval config make sense and is beneficial, or does it serve no purpose? how often are new devices scanned for currently?

## Follow-up prompt

to be clear, if the light is missing, it's only light menubar item should be `Remove`

## Follow-up prompt

>- The tray menu carries Show Elopli, Refresh, All On, All Off, Scan for New Lights, Launch at Login, Reveal Config, and Quit Elopli.

Make sure whenever these items are mentioned, they are in the correct order:
Refresh, Scan for Lights, All On, All Off, ...

> - With no lights, 5 seconds gets a first-run user to a populated list quickly.
- With lights, 60 seconds is cheap and keeps the list current without constant multicast traffic.
- A 120-second fast window after **Scan for New Lights** covers a light that is still booting or reconnecting.

Change it so that with lights, it is not run unless they click "Scan for New Lights"

When "Scan for New Lights" is done, we show the refreshing icon/indicator (the same icon when refresh button is clicked / when perioridic refreshes are done) while the scanning is happening. While scanning is happening, the "Scan for New Lights" should be green. Clicking it again while green finishes the scan early (completes any active scan as usual, but trims the queue so it doesn't poll again).

How long does an actual scan take? When we click scan for lights, it shouldn't double up say every 5 seconds rigidly, it should just keep scanning (staritng another scan automatically upon finish) until the 120s period is finished or until the scan buttton is clicked again to finish scanning. However, how long do scans actually take in seconds? Perhaps it should wait 5 seconds before scans (to prevent hammering if scans take a shorrt time) - is it better to wait 5 seconds between scans?

## Follow-up prompt

Make sure when you finish changes, you refresh the running app so I can review and test.
