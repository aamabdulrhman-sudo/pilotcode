# Openpilot System Context

## Overview
Openpilot is an open-source driver assistance system by comma.ai. It runs on comma four hardware and upgrades the ADAS in 300+ supported cars.

## Hardware
- **comma four**: ARM64 Linux (AGNOS) with Qualcomm Snapdragon SoC
  - 3 cameras: road (forward), driver (facial), wide road
  - IMU (accelerometer + gyroscope)
  - GPS (u-blox or Qualcomm internal)
  - Panda safety microcontroller (CAN bus bridge)
  - WiFi, Bluetooth, LTE modem
- AGNOS: comma's Linux distribution based on Debian

## Architecture

### Process Manager
- **Entry**: `system/manager/manager.py` — supervisord-like process manager
- **Config**: `system/manager/process_config.py` — defines all managed processes
- Each process has a `should_run` condition (onroad/offroad/always)
- Process types: `PythonProcess` (Python), `NativeProcess` (C++ binary), `DaemonProcess` (PID-tracked)

### Key Processes (services.py)
1. **camerad** — Camera capture + H.264 encoding (C++)
2. **modeld** — Vision ML model inference (tinygrad)
3. **plannerd** — Path planning
4. **controlsd** — Lateral + longitudinal control
5. **card** — CAN bus communication (car interface)
6. **pandad** — Panda safety microcontroller bridge
7. **sensord** — IMU sensor reading
8. **ubloxd/pigeond** — GPS
9. **locationd** — Kalman filter localization
10. **selfdrived** — Driving state machine
11. **loggerd** — Data logging
12. **ui** — On-device display (raylib)
13. **athenad** — Cloud connectivity

### Messaging (cereal/)
- Cap'n Proto schema: `cereal/log.capnp`, `cereal/car.capnp`
- Inter-process messaging via ZMQ (msgq): `SubMaster`/`PubMaster`
- Services publish typed messages at fixed frequencies
- Vision frames via shared memory (VisionIPC)

### Parameters (common/params.py)
- Persistent key-value store (file-based on device, SQLite on PC)
- Keys defined in `common/params_keys.h`
- Example: `ControlsParams`, `CarParams`, `IsDriverViewEnabled`, etc.

### Car Interfaces (selfdrive/car/)
- `card.py` — Main car daemon
- Per-car implementations in `selfdrive/car/<maker>/`
- CAN message parsing via `opendbc`

### ML Models (selfdrive/modeld/)
- Vision model: outputs trajectory, lanes, lead car, pose
- Driver monitoring model: face tracking, distraction detection
- tinygrad inference framework on GPU

### Tools
- `tools/replay/` — Route replay
- `tools/sim/` — Simulator
- `tools/plotjuggler/` — Data viz
- `tools/cabana/` — CAN analyzer
- `tools/joystick/` — Manual control

### File System
- `/data/` — Main data partition (openpilot installed here)
- `/data/openpilot/` — Openpilot source code
- `/persist/` — Persistent config
- `/dev/shm/` — Shared memory for VisionIPC
- `/tmp/` — Temp files

### Network
- WiFi management via `system/hardware/tici/hardware.py`
- Cloud connection via `system/athena/athenad.py` (WebSocket to connect.comma.ai)
- SSH access over WiFi or USB networking
- WebRTC streaming via `system/webrtc/`

## Common Operations
- Restart openpilot: `pkill -SIGINT -f manager` or reboot
- Check logs: `journalctl -u openpilot` or `tail -f /data/logs/`
- Get/set params: `python3 -c "from openpilot.common.params import Params; print(Params().get('ParamName'))"`
- SSH into comma four: `ssh comma@<device-ip>`
- View status: `python3 -c "from openpilot.system.manager.manager import Manager; ..."`
