---
name: cat-cursor-customizer
description: 将用户的真实猫咪照片或口头描述转化为 NekoCursor 桌面鼠标光标的专属毛色、体型、脸型、毛长与性格方案（支持 macOS 与 Windows 热重载，零编译即时生效，并支持多轮可视化微调）。当用户发来猫咪照片、想把鼠标光标换成自家小猫、想调整胖瘦或长短毛、想给 NekoCursor 自定义花色/异瞳/白手套/开脸/虎斑/三花/布偶/狸花加白，或想微调已生成的猫咪光标颜色时触发。
---

# NekoCursor 专属猫咪光标定制 Skill

本 Skill 是 **NekoCursor（黑猫光标 / 桌面小猫鼠标）** 的配套 AI 个性化工具。用户在下载安装 `NekoCursor.dmg`（macOS）或 `NekoCursor.exe`（Windows）后，只需发一张自家猫咪的照片（或口头描述毛色与花纹），即可**零编译、热重载**把系统鼠标光标变成自家主子，并支持反复对话微调。

## 什么时候触发
- 用户上传猫咪照片并说「把鼠标换成我家猫」「照着我家猫调个色」「定制一个这个猫咪光标」。
- 用户描述某种花色（如「狸花加白」「蓝白正开脸」「异瞳白猫」「海豹双色布偶」「三花左耳是橘色」「橘白穿高筒白袜」）。
- 用户对当前已生效的自定义猫咪光标提出微调（如「白手套再高一点」「毛色再偏暖/偏灰」「眼睛调绿一点」「叫声再奶一点」）。

## 工作流（严格按 4 步执行）

### 第 1 步：多维度解析猫咪视觉特征
仔细观察用户发来的照片（或描述），按以下 8 个维度提取参数（可参考 [coat-recipes.md](references/coat-recipes.md) 中的高颜值配方基线，避免颜色发脏或过曝）：

1. **主毛色与暗部轮廓 (`furHex`, `rimHex`)**
   - 取猫咪躯干/头顶最自然的中性受光毛色（避开过曝高光和纯黑死暗）。
   - `rimHex` 一般比 `furHex` 暗 30%～45%（黑猫例外：黑猫用稍亮炭灰 `#414141` 勾勒立体边缘）。
2. **虎斑条纹 (`stripeHex`)**
   - 有虎斑（狸花、橘猫、银渐层/美短、美短加白）填比 `furHex` 深 45% 的暗色；纯色/奶牛/布偶/三花可设为 `null`。
3. **眼睛与异瞳 (`eyeHex`, `rightEyeHex`, `pupilHex`, `lidHex`)**
   - **纯黑猫金环眼风**：`pupilHex: null`，`eyeHex: "#EAB73C"`，`lidHex: "#EAB73C"`。
   - **常规清澈大眼**（狸花、蓝白、橘猫、布偶、三花等）：`eyeHex` 为虹膜底色（如浅琥珀 `#F5EDC8`、翡翠绿 `#8FD482`、铜橘 `#E8A848`、布偶蓝 `#7CC6F8`），`pupilHex` 为深瞳孔（如 `#18130E` 或 `#13263A`），`lidHex` 为闭眼睫毛线深色。
   - **鸳鸯眼 / 异瞳**：同时填写 `eyeHex`（左眼）与 `rightEyeHex`（右眼）！
4. **白色加白区域 (`whiteMarkings`)**
   - `colorHex`: 通常用暖雪白 `#FAF8F4`（奶白猫可用 `#FFFDF7`）。
   - `belly` + `bellyScale` (`0.3`～`1.8`): 白肚皮开关与范围。
   - `chestBib` + `chestScale` (`0.3`～`1.8`): 胸口白围兜开关与大小。
   - `muzzle` + `muzzleScale` (`0.3`～`1.8`): 下巴/小嘴套白毛。
   - `noseBlaze`: 是否带经典倒 V「开脸 / 白鼻梁」（蓝白、奶牛、布偶、部分狸花加白常用）。
   - `socks` + `sockHeight` (`0.12`～`0.75`): 四只小白爪 / 白手套高度（`0.20` 短白爪、`0.36` 标准白袜、`0.58` 长筒白靴）。
5. **重点色 / 三花斑块 / 耳尾点缀 (`patches`)**
   - `earLeftHex` / `earRightHex`: 左右耳独立配色（三花、暹罗、布偶重点色必备）。
   - `faceMaskHex` + `faceMaskScale`: 脸部挖煤重点色面罩（暹罗、海豹/蓝重点布偶）。
   - `saddleHex`: 背部马鞍大斑块（三花、奶牛、橘白）。
   - `cheekPatchHex` + `cheekPatchSide` (`"left"` / `"right"` / `"both"`): 脸颊色块（三花/花脸奶牛）。
   - `mouthPatchHex` + `mouthPatchScale` (`0.5`～`1.6`): 嘴巴周围「衔蝉」/ 小胡子花纹（贴合 3D 嘴套曲面，张嘴喵叫时自动淡出）。
   - `noseHex`: 鼻尖点缀色（如砖粉鼻 `#C26B56`、小黑鼻 `#26211D`）。
   - `tailTipHex`: 尾巴尖配色（白尾尖或重点色深尾尖）。
6. **叫声音调 (`voicePitch`)**
   - `0.85`～`0.92`：沉稳大橘 / 胖公猫
   - `0.95`～`1.02`：标准成猫
   - `1.06`～`1.18`：奶猫 / 小母猫 / 娇小黑猫
7. **贴纸描边色 (`stickerHex`)**
   - 绝大多数毛色用 `#F6F6F3` 暖白贴纸边；纯白/极浅白猫用浅暖灰 `#DCDAD4` 防止白底融化。
8. **名字与 ID (`id`, `name`)**
   - 用用户给猫咪起的名字（如 `name: "煤球"`、`id: "meiqiu"`）；未命名则按花色起亲切简称（如 `"我家狸花"`）。

9. **外形和性格（NekoCursor 1.3）**
   - `proportion` 可选 `slim` 纤细、`classic` 经典、`round` 圆润。
   - `faceShape` 可选 `natural` 随体型、`pointed` 尖脸、`round` 圆脸、`bun` 包子脸。
   - `furLength` 可选 `short` 短毛或 `long` 长毛。
   - `personality` 可选 `calm` 安静、`gentle` 温顺、`lively` 活泼。仅在用户描述性格或希望调整互动时设置。
   - 微调时沿用当前猫的 id，只传有变化的字段。例如 `{"id":"meiqiu","proportion":"round","furLength":"long"}` 会保留现有毛色、白袜和花纹。脚本接受 `NEKOCURSOR_BINARY` 指定预览程序。

### 第 2 步：写入热重载配置并立刻生效
调用本 Skill 自带的零依赖脚本写入配置文件（macOS 写入 `~/Library/Application Support/CatCursor/custom-coats.json`，Windows 写入 `%APPDATA%\CatCursor\custom-coats.json`），NekoCursor 运行时会自动读取更新：

```bash
python3 "<SKILL_DIR>/scripts/apply_cat_coat.py" \
  --json '<PROFILE_JSON>' \
  --preview-out /tmp/cat-cursor-preview.png
```

或使用 `--json-file <path>` 传入临时 JSON 文件。脚本会自动：
1. 校验并归一化全部字段（补齐缺省值，防止非法 Hex）；
2. 以新增或合并同 `id` 的方式写入 `custom-coats.json` 并将 `activeCustomId` 设为该猫咪；
3. 自动定位已安装的 `NekoCursor` 可执行文件并渲染 **6 动作预览图**（坐姿 / 走路 / 拍爪 / 睡觉 zZz / 伸懒腰 / 喵叫）输出到 `--preview-out`。

### 第 3 步：视觉自检并呈现给用户
- 如果 `--preview-out` 成功生成，**务必先用读图工具检查渲染出的 6 动作图**，对照用户原图核查：
  - 主毛色明暗和冷暖是否贴近照片？
  - 白围兜、白嘴套、开脸和白手套比例是否自然不突兀？
  - 眼睛颜色和瞳孔对比度是否清晰有神？
- 将效果说明 + 预览图路径呈现给用户，说明配置已保存，运行中的客户端会自动读取，未观察到桌面变化时不要声称已验证。

### 第 4 步：多轮对话微调
当用户提出局部修改（例如「白手套再高一点」「把左耳改成黑色」「眼睛再绿一点」）：
1. 用 `python3 "<SKILL_DIR>/scripts/apply_cat_coat.py" --list` 读取当前配置；
2. 仅增量修改用户提到的字段（保持其余已满意的参数不变）；
3. 重新运行 `apply_cat_coat.py` 热更新并重新输出预览图，直到用户说「就这个，太像了！」为止。

## 常见命令速查
- 查看已保存的全部自定义猫咪：
  `python3 "<SKILL_DIR>/scripts/apply_cat_coat.py" --list`
- 切换回某个已保存的自定义猫咪：
  `python3 "<SKILL_DIR>/scripts/apply_cat_coat.py" --activate <id>`
- 删除某个自定义猫咪：
  `python3 "<SKILL_DIR>/scripts/apply_cat_coat.py" --delete <id>`
