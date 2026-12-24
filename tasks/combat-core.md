实现白榆河渡口的 Godot 纯规则战斗引擎。仅改 game/core/combat/ 和 tests/combat/。按契约实现 preview、resolve，数据用 trial.gd。实现 docs/battle.md 属性、负重、地形、2RN 命中、1RN暴击、反击、追击、剑枪斧弓特性，暂不做技能、养成、支援。写并运行独立测试，涵盖临界速度、隔格射击、兵种、死亡中断、固定种子、预览无副作用。

必读 AGENTS.md、docs/first-playable.md、game/core/contracts/trial.gd，以这里规定的文件名、函数签名、数据键为准。你在独立 Orca 工作树中，其他模块暂不可用，不改主场景或公共文件。无需等待他人，直接完成、测试并在自己分支本地 git commit（含自己的 uid），不推送。通过 Orca worker_done 向主控提供提交哈希、验证证据、限制。
