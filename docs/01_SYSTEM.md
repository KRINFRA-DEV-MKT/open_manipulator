# 1. OMX-AI 시스템 구성

실습은 Leader 조작, Follower 제어, 영상 수집, 정책 추론, 시뮬레이션으로 나뉩니다. 이 경계를 알아야 카메라 연결 실패와 모델 실패를 구별할 수 있습니다.

| 구성 | 역할 | 현재 설정 |
|---|---|---|
| OMX Leader | 사람이 시연하는 입력 장치 | USB 직렬 연결 |
| OMX Follower | 실제 물체를 잡는 로봇 | ROS 제어기 사용 |
| ROS 2 | 관측·명령 전달 | Jazzy, Cyclone DDS, 강사 0 · 교육생 1~10 |
| 손목 카메라 | 실제 관측 영상 | 예시 `/dev/video4`, deploy-view `/wrist_camera/image_raw` |
| Isaac Sim / Isaac Lab | 가상 물리와 장면, 학습 환경 | 설치된 `~/isaacsim`, `~/IsaacLab` |
| LeRobot | 데이터셋·정책·학습 도구 | 새 전환 경로에서 버전 고정 |
| LeIsaac | Isaac Lab과 LeRobot을 연결하는 프로젝트 | OMX 기본 지원으로 간주하지 않음 |

## 교육장 실습 전 확인 사항

**교육장 PC에는 좌석별 ROS_DOMAIN_ID가 미리 할당되어 있습니다.** [LAUNCH.md](../LAUNCH.md) 앞부분의 `39`는 저장소의 일반 설정 예시입니다. 교육장에서는 앞쪽 Teleoperation과 Isaac Sim 실습을 포함해 아래 번호를 사용하세요.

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

![조립이 끝난 OMX-AI 한 세트](assets/omx_ai_20261207/OMX-01.jpg)

*조립이 끝난 OMX-AI 한 세트. 앞쪽이 Leader, 뒤쪽이 손목 카메라를 단 Follower입니다.*

현재 관절 명령은 `joint1`부터 `joint5`, `gripper_joint_1` 순서의 6개 절대 목표각이며 단위는 rad입니다. `gripper_joint_2`는 mimic 관절로, 독립 명령을 예측하지 않습니다. 실제 명령 토픽은 `/leader/joint_trajectory`, 관측은 `/joint_states`입니다.

## 설치와 기동

Docker 기동·진입, ROS 설정, 직렬 장치 지정은 [LAUNCH.md](../LAUNCH.md)를 사용합니다. `/dev/ttyACM0` 같은 번호는 재연결 때 바뀔 수 있으므로 `/dev/serial/by-id/`로 Leader와 Follower를 구분합니다. 이 책에서 다른 장치의 직렬 번호를 독자에게 그대로 복사하도록 안내하지 않습니다.

```bash
cd ~
git clone https://github.com/sybaekrinfra/open_manipulator.git
cd ~/open_manipulator
git rev-parse HEAD
```

![Clone 결과](assets/omx_ai_20261207/OMX-02-clone.jpg)

![저장소 폴더 구조](assets/omx_ai_20261207/OMX-02-Tree-crop.jpg)

*Clone 결과와 저장소 폴더 구조. 사진은 `~/Desktop`에서 실행한 화면이며, 이 문서의 명령은 `~/open_manipulator`를 기준으로 합니다.*

Leader USB만 연결한 상태와 Follower USB만 연결한 상태에서 각각 `ls -al /dev/serial/by-id/`를 실행해 두 장치를 구분합니다.

![Leader만 연결했을 때의 serial ID](assets/omx_ai_20261207/OMX-03.jpg)

![Leader에 이어 Follower만 연결했을 때의 ID](assets/omx_ai_20261207/OMX-04.jpg)

*첫 줄이 Leader, 둘째 줄이 Follower의 ID입니다. 장비마다 ID가 다릅니다.*

![Follower launch 파일의 port_name 기본값](assets/omx_ai_20261207/OMX-05.jpg)

*`omx_f_follower_ai.launch.py`의 `port_name` 기본값에 이 장비의 Follower ID를 넣은 예. 파일을 고치지 않고 `port_name:=` 인자로 넘겨도 됩니다.*

```bash
cd ~/open_manipulator
docker compose -f docker/docker-compose.yml up -d --pull never
./docker/container.sh enter
```

로컬 이미지를 처음 만들 때는 [LAUNCH.md](../LAUNCH.md)의 Docker 빌드 절차를 따릅니다. 컨테이너에 진입하면 좌석별 도메인을 다시 확인하세요.

현재 환경은 uv나 가상환경을 사용하지 않습니다. ROS 입출력은 시스템 ROS Python, 학습·Isaac 실행은 Isaac Sim 내장 Python을 사용합니다. 새 모델 의존성을 설치할 때 기존 Isaac의 torch·numpy를 함께 교체하지 않습니다.

2026-12-03 로컬 확인값은 Isaac Sim `6.0.1-rc.7`, Isaac Lab `6.1.11`, RTX 6000 Ada 약 48GiB입니다. 이것은 LeIsaac 공식 호환 조합을 검증했다는 뜻이 아닙니다. 교육 재현 환경은 실제 사용한 패키지·모델 revision을 함께 기록해야 합니다.

## 원격조작과 모나미 펜 들기

두 보드를 함께 사용할 때는 컨테이너에서 다음 통합 명령을 실행합니다.

```bash
ros2 launch open_manipulator_bringup omx_ai.launch.py
```

## Leader 또는 Follower만 실행하기

앞의 USB 포트 설정과 빌드를 마친 후 호스트에서 컨테이너에 진입합니다.

```bash
cd ~/open_manipulator
./docker/container.sh enter
```

컨테이너에서 좌석별 도메인을 확인하고 **아래 두 명령 중 하나만** 실행합니다.
같은 USB 포트를 사용하는 Teleoperation(`omx_ai.launch.py`)이나 Docker의 Follower bringup 서비스가 이미 실행 중이면 먼저 종료하세요.

### Follower만 실행

교육장에서는 `LAUNCH.md` 앞부분의 일반 `omx_f.launch.py`와 구분해 아래 AI용 실행 파일을 사용합니다. Follower 보드만 연결하고 `omx_f_follower_ai.launch.py`의 `port_name`을 확인합니다.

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

실물 녹화 후 Leader만 종료하려면 통합 실행을 종료하고 두 단독 명령을 각각 별도 컨테이너 터미널에서 실행하세요.

펜을 단단히 쥐도록 Leader 그리퍼 오프셋을 `-0.08`로 설정해 두었습니다(`open_manipulator_bringup/config/omx_l_leader_ai/hardware_controller_manager.yaml`).

![원격조작](assets/omx_ai_20261207/OMX-06.jpg)

*앞쪽 Leader를 손으로 움직이면 뒤쪽 Follower가 같은 자세를 따라갑니다.*

![원격조작으로 펜을 든 Follower](assets/omx_ai_20261207/OMX-07.jpg)

*원격조작으로 모나미 볼펜을 들어 올린 Follower. VLA 자율 파지가 아니라 사람이 Leader로 조작한 결과입니다. 이 로봇 1대에서 10회 중 10회 성공했습니다.*

## 카메라 장치 예시

![카메라 장치 확인](assets/omx_ai_20261207/OMX-08.jpg)

*`ls /dev/video*` 결과. 이 장비에서는 카메라 하나에 `/dev/video0`과 `/dev/video1`이 함께 보입니다.*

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

### 실물 녹화용 손목 카메라

위의 USB 카메라 노드는 `/camera1/image_raw`를 발행합니다. [3장 실물 녹화](03_REAL_DATA.md)에서 사용하는 `deploy-view`는 호스트에서 장치를 직접 열어 `/wrist_camera/image_raw`를 발행합니다. 같은 장치를 사용 중인 카메라 노드를 먼저 종료하세요. 아래 예시의 장치 번호는 확인한 값으로 바꿉니다.

```bash
# 호스트 터미널
cd ~/open_manipulator
ls -al /dev/video*

# 카메라만 확인: RViz 표시 (--no_rviz를 붙이면 토픽 발행만)
./isaaclab/run.sh deploy-view --camera /dev/video4

# 실물 관측을 Isaac에서 확인
./isaaclab/run.sh deploy-view --kit --camera /dev/video4
```

두 `deploy-view` 명령은 둘 중 하나만 실행합니다. 이 화면은 실측 관절을 표시하는 뷰어입니다. 같은 화면에서 보인다는 이유로 가상 물리나 정책 성공률까지 검증된 것은 아닙니다.
