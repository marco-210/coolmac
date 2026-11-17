
# 🎯 coolmac 專案 Agent 開工核心準則 (coolmac Agent Directive)
> ⚠️ **所有 Agent (OpenCode / Claude / Cursor / Windsurf / OmO) 必讀核心約束：**
> 1. **每次開工前，優先從 AGENT_MEMORY.md 與 shared memory 搜尋本專案相關**：
>    - 🏛 **架構約束** (專案結構邊界、技術棧規範、依賴與約定)
>    - 🛠 **工作規範** (型別檢查、代碼風格、測試驗證規範)
>    - 🚫 **過往失敗方案與踩坑記錄** (避免重複過去嘗試失敗的做法)
> 2. **每完成一輪重要決策、找到 bug 根因、確認一個架構選擇**：
>    - 自動寫入專案記憶庫 / `AGENT_MEMORY.md`，標記來源 Agent（OpenCode / Claude / Cursor / Windsurf / OmO）。
> 3. **長期高價值原則**：
>    - 不要記瑣碎對話，只存長期有用知識。
> 4. **自動同步至 GitHub 與網站 (Auto-Sync to GitHub & Website)**：
>    - 每次修改完程式碼並重新打包時，必須執行 `./pack.sh`。
>    - `pack.sh` 會自動重新建置 release 二進位檔、打包 `CoolMac.dmg`、更新 `web/`、部署至 Cloudflare Pages (`https://coolmac.pages.dev`)、commit/push 原始碼至公開 GitHub 倉庫 (`https://github.com/marco-crypto-debug/coolmac`)，並同步 GitHub Release 附件。

# 🧠 AGENT MEMORY MANDATORY INSTRUCTION
> **CRITICAL WORKFLOW RULE FOR ALL CODING AGENTS (OpenCode, Claude Code, Cursor, Windsurf, Copilot, OmO):**
> 1. **BEFORE executing tasks or generating code**: ALWAYS inspect and read `AGENT_MEMORY.md` in the project root.
>    Review what previous agents did, active architectural decisions, and known gotchas.
> 2. **AFTER completing tasks or making design choices**: Log your actions into the Episodic Action Timeline in `AGENT_MEMORY.md`.
> 3. **WHEN REPACKING**: ALWAYS run `./pack.sh` so code and DMG are synced to GitHub and deployed live to `coolmac.pages.dev`.