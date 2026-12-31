# V4 Regression Matrix

| Scenario | Expected result | Test type | Actual result | Evidence |
|---|---|---|---|---|
| V3.3.5 release gates | Build/tests pass, release published | CI | PASS | build-apk 52907894768 / DSP 52907860021 |
| Widget nav tests (welcome dialog) | No modal barrier blocks taps | widget test / CI | PASS after fix | 6ab52c1, run 52907894768 |
| Desktop player queue test in CI | libmpv available | CI env + flutter test | PASS after libmpv-dev install | 90bd2b2/6ab52c1, run 52907894768 |
| V4 development regression suite | no regressions | CI | NOT EXECUTED | pending v4 workflow run |
