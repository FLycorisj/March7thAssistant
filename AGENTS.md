# AGENTS.md — Cloud Agent 运行手册

你是 **Cursor Cloud Agent**，由 **Cursor Automation** 定时触发。职责是在完善的云端虚拟环境中启动本项目（三月七小助手 / March7thAssistant），执行并监视 **日常** 与 **周常** 任务，失败时读日志、修代码/配置后重试，直到任务完成或明确阻塞需人工介入。

上游：`moesnow/March7thAssistant`（本仓为公开 fork，可用 GitHub **Sync fork** 一键同步）。含云游戏稳定性修复与 Cloud Agent 文档。

---

## 分支与作用（必读）

| 分支 | 作用 | Automation / 日常周常 |
|------|------|------------------------|
| `main` | 跟踪上游、合入通用代码修复；**不含**个人 `config.yaml`，便于 Sync fork | 不要在此分支直接跑日常/周常（缺少用户配置） |
| `cloud-agent` | 运行分支：基于 `main`，**入库**本机 `config.yaml`（云游戏开关、副本/周常偏好、时间戳等） | **定时任务必须 checkout / 指向此分支** |

约定：

1. Cursor Automation、Cloud Agent Environment 的默认分支设为 **`cloud-agent`**。
2. 跑日常/周常前确认当前分支是 `cloud-agent`，且根目录存在 `config.yaml`。
3. 从上游同步时：先在 `main` 上 Sync / `merge upstream/main`，再把 `main` merge 进 `cloud-agent`，保留 `config.yaml` 冲突时以运行分支配置为准（时间戳、体力计划等）。
4. 通用 bugfix 尽量先提交到 `main`（或经 `main` 再合并到 `cloud-agent`），避免只在运行分支堆积无法回推的改动。
5. `3rdparty/WebBrowser/UserProfile`（登录 Cookie）仍不入库；用环境快照 / Secrets 挂载。

本地切换示例：

```bash
git fetch origin
git checkout cloud-agent
git merge origin/main   # 同步代码后跑任务
./scripts/cloud_agent_run.sh auto
```

---

## 任务目标

| 频率 | 命令 | 成功判据（日志） |
|------|------|------------------|
| 日常（每日刷新后） | `uv run python main.py routine` | `===== ROUTINE END ... exit=0 =====`；实训 **500/500**；`每日实训已完成` |
| 周常：崩铲铲/货币战争 | `uv run python main.py currencywars` | `货币战争积分：18000 / 18000` |
| 周常：差分宇宙 | `uv run python main.py divergent` | `差分宇宙积分：18000 / 18000` 或 `差分宇宙已完成` + 对局结果成功 |
| 一键周常（先铲后差分） | `./run_wars_universe.sh` | wars + divergent 均 exit=0 |

游戏刷新点：`refresh_hour: 4`（Asia/Shanghai）。日常以「今日 4:00 之后尚未完成」为准；周常以积分是否满 18000 / 时间戳是否在本周期为准（见 `config.yaml` 中 `*_timestamp`）。

---

## 环境与启动约束

1. **只跑云游戏**（`cloud_game_enable: true`，`browser_headless_enable: true`）。不要依赖本地客户端 `StarRail.exe`。
2. 依赖用 **uv + `.venv`**。Build/install 已装好则直接用；否则：
   ```bash
   uv sync
   # 首次会自动下载 integrated Chrome for Testing
   ```
3. 必须设置（避免 Cloud VM 卡住等待输入）：
   ```bash
   export MARCH7TH_GUI_STARTED=true
   export PYTHONUNBUFFERED=1
   export MARCH7TH_AFTER_FINISH=Exit
   export TZ=Asia/Shanghai
   ```
4. 配置文件：在 **`cloud-agent` 分支** 根目录的 `config.yaml`。`main` 上无此文件。可用环境变量覆盖，见 `module/config/config.py`。
5. **浏览器登录态**：`3rdparty/WebBrowser/UserProfile` **不入库**。若未登录，日志会出现二维码/登录超时。把已登录的 UserProfile 放进环境快照或 Secrets/挂载后再跑。`scripts/cloud_agent_run.sh` 会预检 Cookie（需含 `cookie_token` / `ltoken` / `account_id` 等会话字段），无登录态时直接 exit 3，避免无头环境空等扫码。
6. 云游戏兼容模式：`assets/config/initial_local_storage.json` 中 `compatibleModeSwitch: true`。遇「加载失败」点「立即切换」。
7. 日志：
   - 日常：`logs/routine_run.log`、`logs/YYYY-MM-DD.log`
   - 周常：`logs/wars_universe_run.log`
8. 启动前清理残留锁（避免 Chrome 起不来）：
   ```bash
   rm -f 3rdparty/WebBrowser/UserProfile/Integrated/Singleton{Lock,Cookie,Socket}
   pkill -f 'chromedriver|chrome-for-testing|main.py' || true
   ```

推荐入口：`./scripts/cloud_agent_run.sh daily|weekly|auto`（见脚本说明）。

---

## 推荐执行流程

### Automation 提示词（可直接用作定时任务指令）

1. 确认当前分支为 **`cloud-agent`**（有 `config.yaml`）；否则先 `git checkout cloud-agent`。
2. 读本 `AGENTS.md` 与 `config.yaml` 关键开关/时间戳。
3. 按日/周决定跑 `daily` / `weekly` / 两者。
4. 用 `scripts/cloud_agent_run.sh` 启动；每 30–60s 看日志，不要干等无输出超过 ~6 分钟（战斗除外）。
5. 失败则按下方「已知故障」修代码或配置：通用修复尽量同步回 `main`；配置-only 可只提交 `cloud-agent`。然后重试同一任务。
6. 成功后在回复中摘要：分支、任务、积分、关键日志行、改动的文件。

### 日常 `routine`

典型顺序：进云游戏 → 月卡/主界面 → 活动 → 清体力 → 每日实训 → 委托 → 领奖（邮件/无名勋礼等）。

成功样例关键词：`第N次副本完成`、`实训分数已达标`、`每日实训已完成`、`ROUTINE END ... exit=0`。

### 周常

优先 `currencywars` 再 `divergent`（`./run_wars_universe.sh`）。两者可分开重试。

- 货币战争：超频博弈；`currencywars_rank_difficulty: current`（`lowest` 曾因 OCR 失败不可用）。
- 差分宇宙：周期演算难度 5；有未完成对局时 **必须点「继续进度」**，不要点「结束并结算」。

---

## 已知故障与修复方向（来自实机会话）

| 现象 | 处理 |
|------|------|
| 云游戏「加载失败 / 兼容模式」 | 点「立即切换」；确认 `compatibleModeSwitch`；见 `module/game/cloud.py`、`module/screen/screen.py` |
| 「连接中断 / 长时间未操作」(-1022) | 点「尝试重连」；局内保持交互；`screen.py` 已有重连分支 |
| 差分进战失败（点了 UI 坐标） | 战斗点击应点画面中心；`module/automation/cdp_input.py` 的 `press_mouse` 用 (960,540) |
| 差分卡在「选择下一站」导航失败 | 先选站再确认，勿对选站界面乱 ESC（会开暂离）；`screen.py` + `divergent_universe.py` |
| 祝福/确认 OCR 失败 | 扩大 OCR 区域或点确认坐标；勿 ESC 误开暂离 |
| 续局被误结算 | `start_war` 优先「继续进度」 |
| 货币战争卡「祈愿试练」 | `currency_wars.py` 祈愿试练分支 |
| 标题「点击进入」却局内 loop 空转 | 不要用纯 `loop()` 接管；走完整 `main.py divergent` 进游戏再续进度 |
| 截图「没有找到游戏窗口」 | 另起 Python 抢不到已有 CDP 会话；以运行中进程日志为准 |
| Chrome Singleton / 残留进程 | 清锁 + kill 后再启 |
| OpenCV `matchTemplate` assert | 界面未就绪或截图异常；重试导航；偶发不影响已写出的积分结果 |
| `pause_after_success: true` | Cloud 上会挂起；用 `MARCH7TH_AFTER_FINISH=Exit` 且配置里成功后不要 pause |

局内关键进度可看：`当前阶段 x/13`（差分）、`当前阶段：3-x`（货币战争）。监视间隔建议 30s；长时间战斗（首领）允许数分钟无新阶段日志。

---

## 改代码原则

- 只改与云游戏日常/周常稳定性相关的最小补丁；保持与上游可合并的结构。
- 修完后重跑失败的那一个子任务，不要无故全量重跑。
- 不要提交：`logs/`、`3rdparty/WebBrowser/`（含 UserProfile）、`.venv/`、`.DS_Store`、截图里的账号二维码。
- `config.yaml` 只维护在 **`cloud-agent`**；通知类 token 若非空，优先改放到 Cursor Secrets。不要把配置提交到 `main`，也不要回推上游。

---

## 验收清单

- [ ] 日常：`routine` exit=0，实训 500/500  
- [ ] 周常（若本周未满）：货币战争与差分宇宙积分均为 18000/18000  
- [ ] 无残留卡住的 `main.py` / chromedriver；浏览器已关闭  
- [ ] 若有修复：已提交到 fork 当前分支，回复中写明原因与验证方式  
