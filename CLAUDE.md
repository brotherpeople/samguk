# samguk 프로젝트 규칙

## 검토 역할
- 작업 하나(설계 문서 하나, 또는 구현 계획 하나 전체)가 끝나면 `.claude/agents/`의 일곱 역할이 각각 한 번씩 검토한다.
  - history-checker(역사 고증), eiketsuden-fidelity(영걸전 재현), retro-style(레트로 표현), copyright-checker(저작권), story-consistency(이야기 일관성), balance-feel(균형과 손맛), first-time-player(처음 하는 사람)
- 단계마다 하는 검토는 지금처럼 단계 검토자 한 명이 맡는다.
- 상관없는 역할은 「해당 없음」 한 줄로 끝낸다.
- 일곱 검토가 끝나면 결과를 모아 한국어로 사용자에게 보고한다. 지적은 바로 고칠 것과 사용자가 정할 것으로 나눈다.
- 역할 파일이 하위 에이전트 종류로 잡히지 않으면, 일반 에이전트에게 해당 역할 파일을 먼저 읽게 해서 띄운다.
