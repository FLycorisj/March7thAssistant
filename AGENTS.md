# AGENTS.md — Cloud Agent 运行手册

你是 **Cursor Cloud Agent**，由 **Cursor Automation** 定时触发。职责是在完善的云端虚拟环境中启动本项目（三月七小助手 / March7thAssistant），执行并监视 **日常** 与 **周常** 任务，失败时读日志、修代码/配置后重试，直到任务完成或明确阻塞需人工介入。

上游：`moesnow/March7thAssistant`（本仓为公开 fork，可用 GitHub **Sync fork** 一键同步）。含云游戏稳定性修复与 Cloud Agent 文档；**不要**把个人 `config.yaml` / UserProfile 提交进公开仓或回推上游。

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
4. 配置文件：本地 `config.yaml`（gitignore，不进公开 fork）。Cloud Agent 需通过 Cursor Secrets / 环境快照 / 私有挂载提供同名文件。可用环境变量覆盖，见 `module/config/config.py`。
5. **浏览器登录态**：`3rdparty/WebBrowser/UserProfile` **不入库**。若未登录，日志会出现二维码/登录超时。把已登录的 UserProfile 放进环境快照或 Secrets/挂载后再跑。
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

1. 读本 `AGENTS.md` 与 `config.yaml` 关键开关/时间戳。
2. 按日/周决定跑 `daily` / `weekly` / 两者。
3. 用 `scripts/cloud_agent_run.sh` 启动；每 30–60s 看日志，不要干等无输出超过 ~6 分钟（战斗除外）。
4. 失败则按下方「已知故障」修代码或配置，提交到当前分支，再重试同一任务。
5. 成功后在回复中摘要：任务、积分、关键日志行、改动的文件。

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
- `config.yaml` 与通知 token 只放本地或 Cursor Secrets，不要提交到公开 fork。

---

## 验收清单

- [ ] 日常：`routine` exit=0，实训 500/500  
- [ ] 周常（若本周未满）：货币战争与差分宇宙积分均为 18000/18000  
- [ ] 无残留卡住的 `main.py` / chromedriver；浏览器已关闭  
- [ ] 若有修复：已提交到 fork 当前分支，回复中写明原因与验证方式  
