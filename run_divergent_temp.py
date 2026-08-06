"""Enter cloud game and take over an in-progress Divergent Universe run."""
import time
from module.logger import log
from module.game import cloud_game
from tasks.weekly.divergent_universe import DivergentUniverse


def main() -> int:
    if not cloud_game.start_game_process():
        log.error("启动浏览器失败")
        return 1
    if not cloud_game.is_in_game():
        if not cloud_game.enter_cloud_game():
            log.error("进入云游戏失败")
            return 1
        time.sleep(10)

    log.info("云游戏已就绪，开始差分宇宙局内接管 (loop)")
    ok = bool(DivergentUniverse().loop())
    log.info(f"差分宇宙局内接管结束 success={ok}")
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main())
