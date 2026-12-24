实现白榆河渡口的 Godot 棋盘 Node2D，含加权移动和寻路、悬停/点击、格子与攻击/危险/路径/选中高亮、清晰 HP 条和行动标识、移动与攻防冲击飘字动画。仅改 game/battle/map/ 和 tests/map/。按契约调用另一个工作树未来提供的 draw_field、draw_unit，未注入时用简洁占位。鼠标悬停不能死循环刷新，位置用局部坐标。确保小人不被覆盖。为地形费用、阻挡、上限、路径、输入和视觉写并运行独立测试。

必读 AGENTS.md、docs/first-playable.md、game/core/contracts/trial.gd，以这里规定的文件名、函数签名、数据键为准。你在独立 Orca 工作树中，其他模块暂不可用，不改主场景或公共文件。无需等待他人，直接完成、测试并在自己分支本地 git commit（含自己的 uid），不推送。通过 Orca worker_done 向主控提供提交哈希、验证证据、限制。
