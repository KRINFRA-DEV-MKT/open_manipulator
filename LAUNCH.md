# Docker 실행 및 ROS_DOMAIN_ID 설정

모든 호스트 명령은 저장소 루트(`open_manipulator`)에서 실행합니다.

## ROS_DOMAIN_ID가 30으로 나오는 이유

`./docker/container.sh start`는 로컬 Dockerfile을 빌드하지 않고
`robotis/open-manipulator:5.1.4` 배포 이미지를 pull해서 실행합니다.
따라서 로컬 Dockerfile을 수정해도 배포 이미지 내부의 설정은 바뀌지 않습니다.

## Cyclone DDS / ROS_DOMAIN_ID=39로 빌드 및 실행

다음 두 파일의 설정을 확인합니다. 현재 로컬 파일에는 39가 지정되어 있습니다.

- `docker/Dockerfile`: `ROS_DOMAIN_ID=39`, `RMW_IMPLEMENTATION=rmw_cyclonedds_cpp` 설정 및 Cyclone DDS 패키지 설치
- `docker/s6-services/common/ros2_service_run.sh`: `export ROS_DOMAIN_ID=${ROS_DOMAIN_ID:-39}` 설정

Compose에서도 도메인 `39`와 `rmw_cyclonedds_cpp`를 지정합니다.
기존 Zenoh 이미지에는 Dockerfile 변경이 반영되지 않으므로 아래처럼 다시 빌드합니다.

로컬 이미지를 빌드하고 컨테이너를 재생성합니다.

> 컨테이너 재생성 시 볼륨에 저장되지 않은 컨테이너 내부 변경은 사라집니다.
> 필요한 파일은 먼저 백업하세요. 빌드는 시간이 걸릴 수 있습니다.

```bash
docker compose -f docker/docker-compose.yml build
docker compose -f docker/docker-compose.yml up -d --force-recreate --pull never
./docker/container.sh enter
```

컨테이너 안에서 설정을 확인합니다.

```bash
echo "$ROS_DOMAIN_ID"
# 예상 출력: 39
echo "$RMW_IMPLEMENTATION"
# 예상 출력: rmw_cyclonedds_cpp
```

이후 로컬 빌드 이미지를 다시 실행할 때는 다음 명령을 사용합니다.
`container.sh start`를 사용하면 배포 이미지를 다시 pull할 수 있습니다.

```bash
docker compose -f docker/docker-compose.yml up -d --pull never
./docker/container.sh enter
```

Dockerfile이나 이미지에 포함되는 서비스 스크립트를 변경했다면 빌드 및
컨테이너 재생성 절차를 다시 실행합니다.

## 최초 설정: Leader / Follower USB 포트 식별

[ROBOTIS ROS 2 Setup 가이드](https://docs.robotis.com/docs/systems/omx/quick_start_guide/setup_guide/ros2_setup/)의
포트 설정 절차입니다. 보드를 교체하거나 다른 OMX를 연결할 때도 다시 확인합니다.
USB 케이블을 분리하기 전에 실행 중인 Teleoperation / bringup을 `Ctrl+C`로 종료합니다.

### 1. USB-C 케이블을 뽑아 Leader와 Follower 구분

Leader와 Follower의 USB-C를 모두 연결한 상태에서 **호스트 터미널**에서 확인합니다.

```bash
ls -al /dev/serial/by-id/
```

`usb-ROBOTIS_OpenRB-150_...-if00` 형태의 장치 이름을 기록합니다.
이제 **Leader USB-C만 뽑고**, 같은 명령을 다시 실행합니다.

```bash
ls -al /dev/serial/by-id/
```

- 목록에서 사라진 OpenRB 장치가 **Leader**입니다.
- OMX 한 쌍만 연결했다면 남아 있는 OpenRB 장치가 **Follower**입니다.
- 다른 OpenRB 보드도 연결되어 있다면, 공식 가이드처럼 Leader만 연결한 상태와
  Follower만 연결한 상태에서 각각 확인해 구분합니다.

확인 후 Leader USB-C를 다시 연결하고 두 장치가 모두 보이는지 확인합니다.
설정에는 `/dev/ttyACM0` 같은 연결 순서에 따라 바뀌는 번호 대신,
`/dev/serial/by-id/` 아래의 **전체 장치 경로**를 사용합니다.
같은 보드를 사용하는 동안 이 ID는 유지되며, `ttyACM0` / `ttyACM1` 번호가 바뀌면
링크가 가리키는 대상만 바뀝니다. 보드를 교체하면 새 ID를 확인해 아래 설정을 갱신합니다.

### 2. 각 launch 파일의 port_name 수정

현재 저장소는 호스트의 `~/open_manipulator`에 있으므로, **호스트에서** 다음 파일을 엽니다.

```bash
# Leader
nano ~/open_manipulator/open_manipulator_bringup/launch/omx_l_leader_ai.launch.py

# Follower: Teleoperation용
nano ~/open_manipulator/open_manipulator_bringup/launch/omx_f_follower_ai.launch.py

# Follower: 단독 실행용
nano ~/open_manipulator/open_manipulator_bringup/launch/omx_f.launch.py
```

각 파일에서 `DeclareLaunchArgument('port_name', ...)`에 해당하는 부분을 찾아
`default_value`만 앞에서 확인한 장치 경로로 변경합니다.

```python
# omx_l_leader_ai.launch.py의 port_name 기본값
default_value='/dev/serial/by-id/usb-ROBOTIS_OpenRB-150_11D8FB9C50323952582E3120FF071105-if00',

# omx_f_follower_ai.launch.py와 omx_f.launch.py의 port_name 기본값
default_value='/dev/serial/by-id/usb-ROBOTIS_OpenRB-150_B0A3470150323952582E3120FF071F1D-if00',
```

위 값은 저장소를 만든 PC의 장비 한 세트(2026-12-07 기준) 값입니다. 다른 장비에서는 그대로 쓰지 않습니다.
다른 보드를 연결할 때는 실제 출력의 `usb-ROBOTIS_OpenRB-150_...-if00` 전체 이름으로 바꿉니다.
파일을 고치지 않고 실행할 때 `port_name:=/dev/serial/by-id/<장치 이름>` 인자로 넘겨도 됩니다.
이미 파일에 들어 있는 ID가 현재 보드의 ID와 같다면 변경하지 않아도 됩니다.
Nano에서는 `Ctrl+O` → Enter로 저장하고 `Ctrl+X`로 종료합니다.

공식 가이드의 `~/ros2_ws/src/open_manipulator/...`는 컨테이너 내부 워크스페이스 경로입니다.
Docker 안에서 수정하려면 아래 명령을 사용합니다. 컨테이너는 root 사용자이므로
공식 문서의 `sudo nano`에서 `sudo`를 생략합니다.

```bash
# 호스트에서 진입
./docker/container.sh enter

# 컨테이너 안에서 편집하는 경우
nano ~/ros2_ws/src/open_manipulator/open_manipulator_bringup/launch/omx_l_leader_ai.launch.py
nano ~/ros2_ws/src/open_manipulator/open_manipulator_bringup/launch/omx_f_follower_ai.launch.py
nano ~/ros2_ws/src/open_manipulator/open_manipulator_bringup/launch/omx_f.launch.py
```

호스트 저장소가 `/root/ros2_ws/src/open_manipulator/`에 마운트되므로
호스트 또는 컨테이너 중 한 곳에서만 수정하면 됩니다.

### 포트 변경 시 확인할 파일 전체 범위

아래 경로는 저장소 루트 기준입니다.

| 파일 | 역할 / 변경 여부 |
| --- | --- |
| `open_manipulator_bringup/launch/omx_l_leader_ai.launch.py` | Leader 포트: 위 Leader ID 적용 |
| `open_manipulator_bringup/launch/omx_f_follower_ai.launch.py` | Teleoperation 및 Docker OMX bringup 서비스의 Follower 포트: 위 Follower ID 적용 |
| `open_manipulator_bringup/launch/omx_f.launch.py` | 팔로워 단독 실행 포트: 위 Follower ID 적용 |
| `open_manipulator_bringup/launch/omx_ai.launch.py` | Leader / Follower launch를 호출하므로 별도 포트 수정 불필요 |
| `open_manipulator_description/urdf/omx_l/omx_l.urdf.xacro`, `open_manipulator_description/urdf/omx_f/omx_f.urdf.xacro` | 위 bringup launch가 `port_name`을 전달하므로 기본값 수정 불필요 |
| `open_manipulator_description/ros2_control/omx_l.ros2_control.xacro`, `open_manipulator_description/ros2_control/omx_f.ros2_control.xacro` | URDF에서 받은 포트를 하드웨어에 전달하므로 기본값 수정 불필요 |
| `docker/s6-services/open_manipulator_bringup/run` | OMX 모드에서 `omx_f_follower_ai.launch.py`를 실행하므로 별도 ID 수정 불필요 |

현재 Teleoperation / 팔로워 단독 실행에서는 위 **launch 3개 파일**만 맞추면 됩니다.
다른 로봇 모델의 launch, 컨트롤러 YAML, Dockerfile / Compose,
`trajectory_to_isaac.py`, Isaac Sim USD에는 USB ID를 추가할 필요가 없습니다.

사용자 정의 launch나 Xacro 직접 실행으로 하드웨어를 구성할 경우에는 `port_name`에
해당 보드의 고정 경로를 명시적으로 전달합니다. 위 bringup을 거치지 않으면 Xacro의
`ttyACM` 기본값이 사용될 수 있습니다.

### 3. 수정 내용을 컨테이너 워크스페이스에 반영

호스트에서 수정했다면 `./docker/container.sh enter`로 진입한 뒤,
**컨테이너 안에서** bringup 패키지만 다시 빌드합니다.

```bash
cd /root/ros2_ws
colcon build --symlink-install --packages-select open_manipulator_bringup
source install/setup.bash

# 두 장치가 컨테이너에서도 보이는지 확인
ls -al /dev/serial/by-id/
```

이 포트 설정만 변경했다면 Docker 이미지를 다시 빌드할 필요는 없습니다.
두 보드가 연결되고 설정이 반영되었으면 아래 Teleoperation을 실행합니다.

## Teleoperation 실행

컨테이너가 실행 중인 상태에서 다음 순서로 실행합니다.
Cyclone DDS에서는 별도의 Zenoh 데몬을 실행하지 않습니다.

```bash
# 호스트에서 Docker 컨테이너 진입
./docker/container.sh enter

# 컨테이너 안에서 Teleoperation 실행
ros2 launch open_manipulator_bringup omx_ai.launch.py
```

## Isaac Sim으로 Teleoperation 명령 전달

Teleoperation을 실행한 터미널은 유지하고, 새 호스트 터미널에서
Docker에 진입해 변환 스크립트를 실행합니다.

```bash
# 호스트에서 실행
cd ~/open_manipulator
./docker/container.sh enter

# 컨테이너 안에서 실행
export ROS_DOMAIN_ID=39
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
python3 /root/ros2_ws/src/open_manipulator/trajectory_to_isaac.py
```

스크립트는 `/leader/joint_trajectory`의 목표 관절 위치를
`/isaac/joint_command` (`sensor_msgs/msg/JointState`)로 변환해 발행합니다.
스크립트를 실행한 터미널은 유지합니다.

Isaac Sim에서는 ROS Domain ID를 `39`, ROS2 Subscribe Joint State의
Topic Name을 `/isaac/joint_command`로 설정하고, Articulation Controller에
연결한 뒤 Play를 누릅니다.

명령 전달 여부는 ROS 환경이 설정된 별도 터미널에서 확인할 수 있습니다.

```bash
ros2 topic echo /isaac/joint_command --once
```

## 교육장 실습 전 확인 사항

**교육장 PC에는 좌석별 ROS_DOMAIN_ID가 미리 할당되어 있습니다.** 앞에서 사용한 `39`는 저장소의 일반 설정 예시입니다. 교육장에서는 앞쪽 Teleoperation과 Isaac Sim 실습을 포함해 아래 번호를 사용하세요.

| 자리 | ROS_DOMAIN_ID |
| --- | --- |
| 강사 | `0` |
| 교육생 1번 ~ 10번 | 자리 번호와 동일한 `1` ~ `10` |

예를 들어 4번 자리에서는 호스트, Docker 컨테이너, 카메라 노드, ROS 중계와 Isaac Sim의 ROS Domain ID를 모두 `4`로 맞춥니다. **각 ROS 터미널에서 노드를 시작하기 전에** 확인하세요.

```bash
echo "$ROS_DOMAIN_ID"
echo "$RMW_IMPLEMENTATION"
```

저장소의 Docker Compose 기본값은 `39`이므로 컨테이너를 새로 만들면 다시 확인하세요.
값이 비어 있거나 다르면 해당 터미널에서 다음과 같이 설정합니다. 아래 `4`는 본인 자리 번호로 바꾸세요.

```bash
export ROS_DOMAIN_ID=4
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
ros2 daemon stop
ros2 topic list
```

변경은 현재 셸에서 새로 시작한 프로세스에 적용됩니다. 이미 실행 중인 노드는 종료하고 올바른 설정으로 다시 실행하세요. ROS를 사용하지 않는 아래 IL·RL 시뮬레이션은 도메인 설정 없이 실행할 수 있습니다.

## Leader 또는 Follower만 실행하기

앞의 USB 포트 설정과 빌드를 마친 후 호스트에서 컨테이너에 진입합니다.

```bash
cd ~/open_manipulator
./docker/container.sh enter
```

컨테이너에서 좌석별 도메인을 확인하고 **아래 두 명령 중 하나만** 실행합니다.
같은 USB 포트를 사용하는 Teleoperation(`omx_ai.launch.py`)이나 Docker의 Follower bringup 서비스가 이미 실행 중이면 먼저 종료하세요.

### Follower만 실행

Follower 보드만 연결하고 `omx_f_follower_ai.launch.py`의 `port_name`을 확인합니다.

```bash
ros2 launch open_manipulator_bringup omx_f_follower_ai.launch.py
```

### Leader만 실행

Leader 보드만 연결하고 `omx_l_leader_ai.launch.py`의 `port_name`을 확인합니다.
실제 Follower 없이 Leader로 Isaac Lab 시연을 수집할 때 이 방식을 사용합니다.

```bash
ros2 launch open_manipulator_bringup omx_l_leader_ai.launch.py
```

실행 터미널을 유지합니다. 같은 도메인의 다른 컨테이너 터미널에서 다음 명령으로 Leader 메시지를 확인할 수 있습니다.

```bash
ros2 topic echo /leader/joint_trajectory --once
```

## USB 카메라 찾기 및 Camera Node 실행

Isaac Lab의 가상 손목 RGB 카메라만 사용할 때는 이 절을 건너뜁니다.

### 1. 호스트에서 카메라 장치 확인

```bash
# v4l2-ctl이 없을 때만 설치
command -v v4l2-ctl || sudo apt install v4l-utils

v4l2-ctl --list-devices
ls -l /dev/v4l/by-id/
```

카메라가 여러 대라면 대상 USB 카메라를 뽑기 전과 다시 연결한 후의 목록을 비교합니다.
예를 들어 손목 카메라 이름 아래에 `/dev/video4`, `/dev/video5`가 함께 나오면 각각 지원하는 영상 형식을 확인합니다.

```bash
v4l2-ctl -d /dev/video4 --list-formats-ext
v4l2-ctl -d /dev/video5 --list-formats-ext
```

`MJPG`, `YUYV` 등의 영상 형식과 해상도가 표시되는 캡처 장치를 선택하세요.
메타데이터 전용 장치는 제외합니다. 재연결하면 번호가 바뀔 수 있습니다.

### 2. 컨테이너에서 카메라 노드 실행

좌석별 도메인을 확인한 뒤 선택한 장치가 컨테이너에서도 보이는지 확인합니다.
다음은 영상 장치가 `/dev/video4`인 경우입니다.

```bash
ls -l /dev/video4
ros2 launch open_manipulator_bringup camera_usb_cam.launch.py \
  name:=camera1 video_device:=/dev/video4
```

`video_device`를 생략하면 기본값은 `/dev/video0`입니다. 같은 도메인의 다른 컨테이너 터미널에서 영상 수신 주파수를 확인하고 `Ctrl+C`로 확인을 마칩니다.

```bash
ros2 topic hz /camera1/image_raw
```

## Isaac Lab 펜 리프트 실습

호스트에 설치한 `~/isaacsim`과 `~/IsaacLab`을 사용합니다. 아래 명령은 **호스트의 저장소 루트**에서 실행하세요.

| 실습 목적 | 시작 단계 | 실물 장비 |
| --- | --- | --- |
| 교육용 모델 실행 및 비교 | [배포 체크포인트 실행](#배포-체크포인트-실행) | 없음 |
| 시연 생성부터 IL·RL 학습까지 | [자동 시연과 IL·RL 학습](#자동-시연과-ilrl-학습) | 없음 |
| 직접 조작한 시연 녹화 | [Leader로 시연 수집](#leader로-시연-수집) | Leader |

### 배포 체크포인트 실행

먼저 IL 정책이 손목 RGB와 관절 상태를 이용해 펜을 집는 과정을 확인합니다.

```bash
cd ~/open_manipulator
./isaaclab/run.sh policy --checkpoint isaaclab/checkpoints/pen_il.pt \
  --usd open_manipulator_description/urdf/omx_f/omx_f/omx_f.usda \
  --pen_usd monami_153.usda --episodes 5 --seed 3000 --viz kit
```

다음으로 동일한 초기 상태에서 모방학습(BC)과 강화학습 보정을 추가한 정책(BC+PPO)을 비교합니다.
`pen_rl.pt`에는 기준 BC 모델도 들어 있습니다. 화면 없이 평가하려면 `--viz none`을 사용하세요.

```bash
./isaaclab/run.sh rl --mode evaluate --checkpoint isaaclab/checkpoints/pen_rl.pt \
  --usd open_manipulator_description/urdf/omx_f/omx_f/omx_f.usda \
  --pen_usd monami_153.usda --eval_episodes 5 --eval_seed 2000 --viz kit
```

펜 최저점이 작업면에서 3 cm 이상 올라가고 양쪽 손가락 접촉과 수직 속도 조건이 0.5초 유지되면 성공입니다.
고정 시작 자세와 펜 위치 XY ±4 mm, yaw ±0.04 rad 범위에서 두 정책 모두 비교 평가 5회 중 5회 성공했습니다.
PPO의 성능 향상이나 실물 로봇에서의 성공은 확인되지 않았습니다. [평가 기록 및 체크포인트 설명](isaaclab/checkpoints/README.md)을 참고하세요.

### 자동 시연과 IL·RL 학습

같은 호스트 터미널에서 순서대로 실행합니다. 새 실험을 시작할 때는 `RUN_ID`를 새 이름으로 바꾸세요.

```bash
cd ~/open_manipulator
export RUN_ID=class01
./isaaclab/pen_auto.sh expert   # 자동 시연 16회
./isaaclab/pen_auto.sh il       # 성공 시연으로 BC 학습
./isaaclab/pen_auto.sh policy   # BC 단독 평가
./isaaclab/pen_auto.sh rl       # BC 위에 PPO 보정 학습
./isaaclab/pen_auto.sh eval     # 새 초기 상태에서 두 정책 비교
```

결과는 Git에서 제외된 `isaaclab/agents/class01/`에 저장됩니다.
학습 모델은 `il/best.pt`, `rl/best.pt`이고 평가 결과는 `il_eval.json`, `paired.json`입니다.
교육용 배포본은 `isaaclab/checkpoints/`에서 별도로 관리합니다.

`pen_auto.sh all`은 SmolVLA 학습과 평가까지 포함합니다. IL·RL만 실습할 때는 위 단계만 실행하세요.
자세한 설명은 [자동 시연 IL](isaaclab/IL_Virtual.md)과 [PPO 보정 학습](isaaclab/PEN_LIFT_RL.md)을 참고하세요.

### Leader로 시연 수집

직접 시연하려면 컨테이너에서 Leader 단독 실행 또는 Teleoperation을 유지합니다.
앞의 `trajectory_to_isaac.py`는 이 과정에 필요하지 않습니다.

**호스트 터미널 1**에서 좌석별 도메인과 Cyclone DDS 설정을 확인하고 중계를 실행합니다.

```bash
cd ~/open_manipulator
echo "$ROS_DOMAIN_ID"
./isaaclab/run.sh relay --topic /leader/joint_trajectory --port 15339
```

**호스트 터미널 2**에서 가상 손목 카메라와 함께 시연을 녹화합니다. 이미 사용한 데이터셋 이름은 새 이름으로 바꾸세요.

```bash
cd ~/open_manipulator
./isaaclab/run.sh record --task pen_lift --input_source udp --port 15339 \
  --gripper_profile precision --contact_profile robust \
  --control_hz 30 --physics_hz 480 --rgb --width 320 --height 240 \
  --position_jitter 0.004 --yaw_jitter 0.04 --seed 43 \
  --auto_save_success --viz kit \
  --dataset isaaclab/datasets/pen_teleop_001.hdf5
```

녹화 터미널에 명령을 입력하고 Enter를 누릅니다. `r`로 시작하면 리프트 성공 시 자동으로 저장됩니다.
`f`는 실패 저장, `d`는 버리기입니다. 다음 시연 전에 Leader를 시작 자세로 되돌리고 `reset`을 입력합니다.
`q`로 종료한 뒤 [사람 시연으로 IL 학습하기](isaaclab/PEN_LIFT_IL.md)를 참고하세요.

### 시연 데이터 확인 및 리플레이

자동 시연은 아래 예시를 사용합니다. 직접 녹화했다면 첫 줄을 `DATASET=isaaclab/datasets/pen_teleop_001.hdf5`로 바꾸세요.

```bash
DATASET=isaaclab/agents/class01/pen.hdf5
./isaaclab/run.sh inspect --dataset "$DATASET"
./isaaclab/run.sh replay --dataset "$DATASET" --episode demo_0 --mode states --rgb --viz kit
```

`inspect`에서 확인한 성공 시연 번호를 `demo_0` 자리에 넣습니다. `states`는 저장된 상태를 복원합니다.
목표 관절각으로 물리를 다시 계산하려면 다음 명령을 사용합니다.

```bash
./isaaclab/run.sh replay --dataset "$DATASET" --episode demo_0 --mode actions --rgb --viz kit
```

`actions` 리플레이는 관절 재현 오차를 확인하는 용도입니다. 학습한 정책의 리프트 성공률은 위의 정책 평가 명령으로 확인하세요.

## 교육용 IL·RL 체크포인트로 바로 실행하기

재학습이나 원본 시연 파일 없이 실행할 수 있습니다. **교육생은 먼저 가상 환경에서 두 정책을 비교하고, 실물에서는 IL의 이동 없는 검사부터 진행합니다.** 두 모델 모두 가상 시연으로 학습했으며 실물 파지 성공은 검증하지 않았습니다.

| 모델 | Isaac Lab | 실제 Follower |
| --- | --- | --- |
| `pen_il.pt` | IL 단독 실행 | 손목 영상으로 추론, 이동 전 검사 및 실행 지원 |
| `pen_rl.pt` | 내장된 IL과 IL+PPO 비교 | 현재 `deploy`는 PPO 보정을 지원하지 않음 |

### 1. 호스트에서 파일 확인 및 가상 실행

저장소 루트에서 실행합니다. 아래 명령은 실물 로봇에 명령을 보내지 않습니다.

```bash
cd ~/open_manipulator
(cd isaaclab/checkpoints && sha256sum -c SHA256SUMS)
```

네 파일이 모두 `OK`인지 확인하세요. `config.json`과 `pen_il_reference.h5`는 IL 학습 시연 12개의 시작 자세와 목표각 범위를 읽는 데 사용합니다. 이 HDF5에는 영상이 없어 재학습이나 리플레이에는 원본 시연이 필요합니다.

**IL로 펜 들기** — 교육용 모델을 한 번 실행합니다.

```bash
./isaaclab/run.sh policy --checkpoint isaaclab/checkpoints/pen_il.pt \
  --usd open_manipulator_description/urdf/omx_f/omx_f/omx_f.usda \
  --pen_usd monami_153.usda --episodes 1 --seed 3000 --viz kit
```

**RL 보정 비교** — 같은 초기 상태에서 `BC`와 `BC+PPO`가 차례로 실행됩니다. 터미널의 `success`, `height`, `return`을 비교하세요.

```bash
./isaaclab/run.sh rl --mode evaluate --checkpoint isaaclab/checkpoints/pen_rl.pt \
  --usd open_manipulator_description/urdf/omx_f/omx_f/omx_f.usda \
  --pen_usd monami_153.usda --eval_episodes 1 --eval_seed 2000 --viz kit
```

### 2. 실물 IL 실습 준비

1. Leader와 통합 Teleoperation을 종료합니다. 컨테이너에서 [Follower만 실행](#follower만-실행) 절의 `omx_f_follower_ai.launch.py`만 유지합니다.
2. 같은 카메라를 사용하는 USB 카메라 노드와 `deploy-view`를 종료합니다. 아래 `/dev/video4`는 실제 손목 카메라 번호로 바꾸세요.
3. 호스트와 컨테이너의 도메인이 같은지 확인합니다. 강사는 `0`, 교육생은 자리 번호 `1`~`10`입니다. 호스트에서 다음 명령을 실행합니다.

```bash
cd ~/open_manipulator
source /opt/ros/jazzy/setup.bash
export RMW_IMPLEMENTATION=rmw_cyclonedds_cpp
echo "$ROS_DOMAIN_ID"
ros2 topic info /leader/joint_trajectory --verbose
ros2 topic echo /joint_states --once
```

자기 자리의 Follower가 명령을 구독하고, 다른 명령 발행자가 없으며, 관절 상태가 수신될 때만 진행하세요. 도메인이 비어 있거나 다르면 [교육장 실습 전 확인 사항](#교육장-실습-전-확인-사항)을 먼저 적용합니다.

### 3. 이동 없이 시작 자세와 IL 추론 확인

아래 Bash 배열은 이후 명령에 공통으로 쓰므로 같은 호스트 터미널에서 순서대로 실행하세요. `--viz kit`은 실측 관절과 카메라를 표시합니다. 실물 이동 여부는 `--execute`가 결정합니다.

```bash
IL_DEPLOY=(
  ./isaaclab/run.sh deploy
  --checkpoint isaaclab/checkpoints/pen_il.pt
  --reference_dataset isaaclab/checkpoints/pen_il_reference.h5
  --camera /dev/video4 --viz kit
)

# 현재 자세에서 학습 시작 자세까지의 정렬만 미리 확인
"${IL_DEPLOY[@]}" --align_start

# 현재 손목 영상과 관절 상태로 추론하고 경로 검사
"${IL_DEPLOY[@]}"
```

첫 명령은 자세를 바꾸지 않습니다. 두 번째 명령에서 시작 자세 차이로 중단되면 강사와 함께 자세를 확인하고 다시 검사하세요. 검사 기준을 완화하거나 실패한 계획을 실행하지 마세요. 결과는 호스트의 `isaaclab/deployments/` 아래 실행별 폴더에 저장됩니다.

### 4. 실제 Follower로 IL 실행하기 (강사 감독)

**아래 명령은 팔과 그리퍼를 실제로 움직입니다.** 학습 장면의 펜 중심은 베이스 기준 XY `(0.24, 0) m` 부근이며 위치 변화는 ±4 mm였습니다. 작업면 높이, 카메라 방향, 펜 위치와 이동 공간을 확인하세요. 이 정책은 시작 영상에서 전체 동작을 예측하며 이동 중 충돌 회피나 미끄러짐 보정을 하지 않습니다.

이동 없는 검사를 통과한 상태에서 시작 자세를 유지하고, 주변 사람이 팔의 동작 범위에서 벗어난 뒤 정지 수단을 확보한 경우에만 별도로 실행하세요. 아래 명령은 새 관측으로 다시 추론합니다.

```bash
"${IL_DEPLOY[@]}" --speed 0.30 --gripper_speed 0.20 --execute
```

자동 정렬까지 필요한 경우 [실물 배포 가이드](isaaclab/PEN_LIFT_Deploy.md)의 정렬 절차를 참고하세요. `--align_start`와 `--execute`를 함께 사용하면 정렬 후 정책 실행까지 이어집니다. 교육장에서는 해당 가이드의 도메인 예시 대신 좌석별 ID를 사용합니다.
