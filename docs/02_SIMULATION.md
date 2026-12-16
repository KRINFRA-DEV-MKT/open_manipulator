# 2. 시뮬레이션에서 배우는 데이터 수집과 모방학습

시뮬레이션의 목적은 로봇의 구조, 관측과 액션의 관계, 에피소드 기록·재생, 정책 평가 과정을 반복해서 실험하는 데 있습니다. 가상 장면에서의 성공을 실제 로봇의 성공으로 옮겨 적지 않습니다.

![Isaac Lab의 OMX-AI와 모나미 펜 작업 장면](assets/monami_20261203/bc/01_overview.png)

*실제 Isaac 실행에서 캡처한 작업 장면입니다. 접촉과 가상 리프트의 단계별 사진·측정 결과는 [9장](09_MONAMI_CASE.md)에 있습니다.*

## 실습 경로

Leader를 연결하는 경우에만 [1장](01_SYSTEM.md)에서 단독 또는 통합 실행을 선택합니다. [LAUNCH.md](../LAUNCH.md)와 동일하게 일반 Isaac Sim의 ROS 연결과 Isaac Lab 실습을 구분합니다. 배포 모델과 자동 학습은 실물 로봇, ROS 중계, USB 카메라 없이 실행할 수 있습니다. 아래의 일반 Isaac Sim 연결은 Leader를 이용할 때만 참고하세요.

## Isaac Sim에 실물 OMX 연결하기

Follower 모델을 Isaac Sim에 올리는 방법은 두 가지입니다. URDF(`open_manipulator_description/urdf/omx_f/omx_f.urdf`)를 File > Import로 변환하거나, 저장소의 USD(`open_manipulator_description/urdf/omx_f/omx_f/omx_f.usda`)를 엽니다.

![URDF Import 창](assets/omx_ai_20261207/OMX-10.jpg)

*URDF Import 창. ROS Package List에 `open_manipulator_description` 패키지와 로컬 폴더를 연결합니다. 변환 결과는 원본을 덮어쓰지 않도록 새 폴더에 저장합니다.*

![URDF 원본](assets/omx_ai_20261207/OMX-11-crop.jpg)

*URDF 원본의 링크·관절 정의. 메시는 `package://open_manipulator_description/...` 경로로 참조하므로 Import할 때 패키지 연결이 필요합니다.*

![기존 USD의 링크·관절 트리](assets/omx_ai_20261207/OMX-12.jpg)

*기존 USD `urdf/omx_f/omx_f/omx_f.usda`를 열고 Robot Inspector로 본 링크·관절 트리.*

일반 Isaac Sim 장면에서는 `Leader → /leader/joint_trajectory → trajectory_to_isaac.py → /isaac/joint_command → ROS 2 OmniGraph → 가상 Articulation` 경로를 씁니다. 실행 명령은 [LAUNCH.md](../LAUNCH.md)의 "Isaac Sim으로 Teleoperation 명령 전달"에 있습니다.

![관절 상태 발행 OmniGraph](assets/omx_ai_20261207/OMX-13-Pub.jpg)

![명령 구독 OmniGraph](assets/omx_ai_20261207/OMX-13-Sub.jpg)

*OMX ROS 2 OmniGraph. 위는 관절 상태 발행(Publish Joint State), 아래는 명령 구독(Subscribe Joint State → Articulation Controller)입니다.*

![Leader와 가상 OMX](assets/omx_ai_20261207/OMX-14.jpg)

*Leader를 움직이면 화면의 가상 OMX가 같은 자세를 취합니다. 이 사진은 아래 Isaac Lab 녹화 장면에서 찍었습니다.*

## Isaac Lab 펜 리프트 실습

호스트에 설치한 `~/isaacsim`과 `~/IsaacLab`을 사용합니다. 아래 명령은 **호스트의 저장소 루트**에서 실행하세요.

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
PPO의 성능 향상이나 실물 로봇에서의 성공은 확인되지 않았습니다. [평가 기록 및 체크포인트 설명](../isaaclab/checkpoints/README.md)을 참고하세요.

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
자세한 설명은 [자동 시연 IL](../isaaclab/IL_Virtual.md)과 [PPO 보정 학습](../isaaclab/PEN_LIFT_RL.md)을 참고하세요.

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
`q`로 종료한 뒤 [사람 시연으로 IL 학습하기](../isaaclab/PEN_LIFT_IL.md)를 참고하세요.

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

## Isaac Lab 기록·재생 화면

![Isaac Lab 녹화 장면의 4분할 화면](assets/omx_ai_20261207/OMX-14-Isaac.jpg)

![relay·record 터미널과 Leader](assets/omx_ai_20261207/OMX-16-2.jpg)

*Isaac Lab 녹화 장면의 4분할 화면(Top·Front·Overview·Robot Camera)과, relay·record 터미널을 띄운 채 Leader를 움직이는 모습. 기본 예제는 큐브 장면입니다. `--rgb`를 주고 실행해도 오른쪽 아래 Robot Camera 칸이 비어 있습니다(2026-12-07, 원인 미확인).*

![펜 장면으로 실행한 Isaac Lab](assets/omx_ai_20261207/OMX-17-Start.jpg)

*펜 장면(`--task pen_lift`)으로 실행한 Isaac Lab과 실행 터미널. 터미널에 관절 stiffness·damping과 펜 접촉 설정이 출력됩니다.*

![inspect 출력](assets/omx_ai_20261207/OMX-17-Inspect.jpg)

*`inspect` 출력. 실물 시연 데이터 `pen_class_001.hdf5`의 메타데이터(관측 도메인 `real`, 관절 이름, 영상 크기, 작업 지시문)와 에피소드별 배열 크기가 나옵니다.*

![가상 시연 replay](assets/omx_ai_20261207/OMX-17-Replay.jpg)

*가상 시연 `pen_teleop_001.hdf5`를 `replay --viz kit`로 재생하는 화면. 이 재생은 실물 로봇에 명령을 보내지 않습니다.*

## 물리 모델을 먼저 확인하는 이유

펜을 관통하는 현상은 충돌체 누락, 충돌 근사, 빠른 목표 변화, 시간 간격, 접촉·구동 설정을 함께 점검해야 합니다. 외형 메시가 속이 빈 모양이라는 사실만으로 원인을 단정하지 않습니다. 충돌체를 시각화하고 손가락과 펜에 실제 접촉이 생기는지 확인합니다.

stiffness는 목표각 오차에 대한 복원 강도, damping은 움직임을 감쇠하는 항으로 이해합니다. 값을 올리는 것만으로 잡기가 좋아지는 것은 아닙니다. 토크·속도 제한, 마찰, 물체 질량, 접촉 계산과 함께 결과가 달라집니다. 조정값은 데이터·모델에 남기고 다른 설정의 시연을 무심코 섞지 않습니다.

## 평가에서 구분할 것

상태 재생은 저장한 위치를 복원하므로 물리적 파지의 재현 시험과 다릅니다. 액션 재생은 접촉을 다시 계산하므로 오차가 생길 수 있습니다. 시뮬레이션 성공 판정에는 물체 높이와 유지 조건을 쓰지만, 실제 카메라 시연에는 존재하지 않는 물체의 정답 상태를 만들어 넣지 않습니다.

가상 자동 시연 학습과 그리퍼 재학습 결과는 [가상 IL 기록](../isaaclab/IL_Virtual_RESULTS_20261202.md), [그리퍼 실험 기록](../isaaclab/IL_Gripper_RESULTS_20261202.md)에 있습니다. 이전 가이드의 모든 중간 명령을 책의 권장 절차로 복제하지 않고, 사용한 환경과 결과를 함께 제시합니다.
