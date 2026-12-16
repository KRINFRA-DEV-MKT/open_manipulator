# PEN_LIFT 자동 학습 및 교육용 체크포인트

저장소 루트에서 Isaac Sim과 Isaac Lab을 설치한 GPU 환경으로 실행합니다. 실제 로봇과 ROS는 사용하지 않습니다.

```bash
RUN_ID=class01 ./isaaclab/pen_auto.sh all
```

각 단계를 따로 실행하려면 같은 `RUN_ID`를 지정하고 `all` 대신 아래 단계 이름을 사용합니다. 새 실험은 새 이름으로 시작하세요.

| 단계 | 수행 내용 |
|---|---|
| `expert` | 자동 시연 16회. XY ±4 mm, yaw ±0.04 rad, precision 그리퍼, robust 접촉 |
| `il` | 성공 시연을 학습과 검증으로 분리하고 초기 영상과 관절 상태로 256스텝을 예측하는 BC 학습 |
| `policy` | 새 초기 조건 5회로 BC 단독 실행 평가. 시작 시드 3000 |
| `rl` | BC를 고정하고 관절별 최대 0.003 rad 보정을 PPO로 8회 학습. 짧은 실습용 설정 |
| `eval` | 학습 중 평가와 분리한 시드 2000–2004에서 BC와 BC+PPO를 같은 초기 상태로 비교 |
| `convert` | VLA 의존성 설치 후 자동 시연을 LeRobot 형식으로 변환 |
| `vla` | SmolVLA를 1,000스텝 미세조정하고 검증 손실로 모델 선택 |
| `sim` | SmolVLA를 기본 펜 위치에서 300스텝 실행해 리프트 여부 확인 |

VLA는 자동 시연에서 직접 학습합니다. 첫 실행에는 모델 다운로드가 필요합니다. VLA를 다시 실행하려면 해당 모델과 짝을 이루는 변환 데이터 폴더도 보관하세요.

후보와 로그는 Git에서 제외한 `isaaclab/agents/<RUN_ID>/`에 둡니다. 검토한 배포본만 `isaaclab/checkpoints/`에 복사합니다. 성공은 펜 최저점 3 cm 이상, 양쪽 손가락 접촉과 수직 속도 조건을 0.5초 유지한 경우입니다. 이 평가는 고정된 시작 자세와 좁은 펜 위치 범위에 한정됩니다. 실물 동작은 검증하지 않았습니다.

## 교육생용 실행

저장소 루트에서 아래 명령으로 IL 정책을 실행합니다. 화면 없이 평가하려면 `--viz kit`을 `--viz none`으로 바꾸세요.

```bash
./isaaclab/run.sh policy --checkpoint isaaclab/checkpoints/pen_il.pt \
  --usd open_manipulator_description/urdf/omx_f/omx_f/omx_f.usda \
  --pen_usd monami_153.usda --episodes 5 --seed 3000 --viz kit
```

PPO 비교 실습에서는 BC가 내장된 파일 하나로 두 정책을 평가합니다. 아래 명령은 원본 시연 파일 없이 실행할 수 있습니다.

```bash
./isaaclab/run.sh rl --mode evaluate --checkpoint isaaclab/checkpoints/pen_rl.pt \
  --usd open_manipulator_description/urdf/omx_f/omx_f/omx_f.usda \
  --pen_usd monami_153.usda --eval_episodes 5 --eval_seed 2000 --viz none
```

## 시뮬레이션 평가 결과

자동 시연 16/16 성공, 학습 12개, 검증 4개입니다. 기본 실습에는 `pen_il.pt`를 권장합니다. BC 단독 실행에서 5/5 성공했고, 아래의 별도 비교 평가에서도 5/5 성공했습니다.

| 파일 | 선택 시점 | 같은 초기 조건에서 성공 | 평균 보상 |
|---|---:|---:|---:|
| `pen_il.pt` | 1,363 에포크 | 5/5 | 19.796 |
| `pen_rl.pt` | PPO 4회 업데이트 | 5/5 | 19.794 |

보정에 따른 성능 향상은 관찰되지 않았습니다. `pen_rl.pt`는 보정 정책을 비교하는 실습용입니다. [에피소드별 평가 기록](evaluation.json)과 [SHA-256](SHA256SUMS)을 함께 제공합니다.

## SmolVLA 평가

1,000스텝 미세조정 후 검증 884프레임의 손실은 0.01934였습니다. 기본 위치에서 두 설정 모두 펜을 들어 올리지 못해 배포 대상에서 제외했습니다.

| 제어 스텝 | 재계획 간격 | 팔 / 그리퍼 속도 한도(rad/s) | 명령 제한 적용 | 리프트 |
|---:|---:|---:|---:|---|
| 300 | 5 | 0.3 / 0.2 | 300회 | 실패 |
| 450 | 25 | 1.2 / 0.8 | 101회 | 실패 |
