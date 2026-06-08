# AGENTS

## Current Truth

- Project name: 基于 HarmonyOS 特性融合的计算机考研答题系统设计与实现
- Current local path: `F:\ai_work\cxpp2`
- Current local state: Git repository initialized and connected to `origin`
- Current default branch: `main`
- Current project phase: second-stage enhancement planning and implementation in progress after defense feedback
- Formal development directory: `cxpp2`
- Remote repository: `git@github.com:bcygood/cxpp2.git`

## Confirmed Scope

- The project direction has changed from the previous canceled topic.
- The new topic is a HarmonyOS-based graduate project.
- The core content is answering `408` multiple-choice exam questions.
- A ranking system is expected in addition to the answer workflow.
- The implementation should use HarmonyOS official APIs and technologies where practical.
- The implementation language is `ArkTS`.
- Data is stored locally on the device side.
- Nickname-only participation is acceptable.
- Manual question import by the student side is acceptable.
- Final demo should use a real device.
- The available acceptance device is a Huawei Mate 60 Pro.
- Device model code confirmed from screenshot: `ALN-AL80`
- Device OS confirmed from screenshot: `HarmonyOS 6.0.0`
- Device software version confirmed from screenshot: `6.0.0.130 SP25`
- A HarmonyOS feature display is required, with "智感握姿" originally mentioned as an example.

## Current Implemented Mainline

- Home page with nickname input and local stats
- Question-bank import
  - built-in sample import
  - device JSON file import
  - pasted JSON import
- Local question-bank persistence
- Single-choice quiz workflow
- Automatic scoring
- Result detail page
- Local history records
- Local ranking board
- Clear question bank
- Clear history records
- Home-page floating navigation preferences
  - left-hand / right-hand switching
  - show / hide switching
- HarmonyOS 2x2 service card
  - display question count
  - display latest score
  - support quick jump into app pages

## Second-Stage Enhancement Target

- Shift from a demonstration-style answering app to a more complete `408` exam-training system.
- Keep question type as single-choice for scope control.
- Add stronger `408` fields and display dimensions: subject, year, difficulty, knowledge point, source, and analysis.
- Add question-number navigation in the quiz page.
- Add early submission support.
- Add lightweight paper-generation / training-mode logic:
  - all questions
  - random practice
  - subject-specific practice
  - difficulty-specific practice
- Add result analysis by subject, difficulty, unanswered questions, and weak knowledge points.
- Add a lightweight computer-side backend and database in a later step.
- App-side backend question sync has been added as a low-risk bridge:
  - App keeps the local answering mainline.
  - Backend manages and stores questions with SQLite.
  - App can fetch `/api/questions` from the backend and write the result into local cache.
- App-side score submission has been added as a non-blocking backend bridge:
  - App saves local records first.
  - App then asynchronously posts records to `/api/records`.
  - Ranking page can read backend records and display a backend score section.
- Backend paper generation is now connected:
  - App reads backend paper entries from `/api/papers`.
  - Clicking a backend paper calls `/api/papers/generate`.
  - App enters quiz directly with the questions returned from the backend-generated paper.
  - Paper center no longer displays local fallback paper cards; if backend is unavailable, it shows an empty/error state and retry entry.
- Backend wrong-question review is now connected:
  - Wrong-book page reads `/api/wrong-questions`.
  - Backend wrong-question section displays SQLite-based wrong-count aggregation.
- Product direction for final delivery:
  - Backend should become the primary data source.
  - Student-facing App should focus on paper center, practice, wrong-book, score analysis, and ranking.
  - Local import, built-in sample import, manual backend sync, demo ranking data, and other test/fallback entries should be hidden, demoted to admin/debug, or removed before final delivery if backend flow is stable.
- Huawei account one-tap login is a possible later requirement, but it is not implemented yet because formal signing and AppGallery Connect credentials are not available.
- Put thesis rewrite and compression-ratio optimization after code mainline enhancement.
- Prepare for a more realistic `408` question bank import later; current sample questions are not enough for final defense quality.

## Validated State

- The HarmonyOS project opens and runs in DevEco Studio.
- `assembleHap` passes on the current development machine.
- The simulator mainline has been manually verified.
- Verified simulator flow:
  1. enter nickname
  2. import question bank
  3. start quiz
  4. answer and submit
  5. view result details
  6. view ranking
  7. view history
  8. clear question bank
  9. clear history
  10. switch floating navigation left / right
  11. hide / show floating navigation
  12. add service card and verify quick jumps
- UI cleanup for the first-stage pages has been completed.
- Major deprecated routing/toast usage has been replaced with safer helpers.
- Second-stage App enhancements have been compiled successfully:
  - 408 metadata display
  - paper center / training modes
  - question-number navigation
  - early submission
  - score analysis by subject, difficulty, unanswered questions, and weak knowledge points
  - wrong-book retry
  - backend question sync entry in the training-data sync page
  - backend score submission and backend score section on the ranking page
  - backend paper generation from the paper center
  - backend wrong-question review section in the wrong-book page

## Not Yet Validated

- Formal signed installation on a real device
- Full end-to-end acceptance on the Mate 60 Pro
- Huawei account one-tap login
- Cross-device or online ranking
- Real-device card behavior beyond basic add/display/jump verification
- Card proactive refresh behavior after local data changes
- Online wrong-book sync, online wrong-question retry, and fully backend-driven paper list

## Documentation Status

- Conversation source exists: `毕业设计交流记录.txt`
- Project baseline exists: `项目设计文档.md`
- Client communication draft exists: `甲方确认书（微信版）.md`
- First-stage implementation plan exists: `第一阶段实施清单.md`
- Data schema docs exist:
  - `题库导入JSON样例.md`
  - `本地数据库表设计.md`
- Operation and delivery docs exist:
  - `运行说明.md`
  - `签名说明.md`
  - `真机验收清单.md`
  - `交付清单.md`
  - `仓库目录说明.md`
  - `README.md`
- HarmonyOS card docs exist:
  - `HarmonyOS服务卡片亮点方案.md`
  - `HarmonyOS服务卡片实现清单.md`

## Constraints

- Do not describe unverified real-device capability as formally completed.
- Keep the delivery mainline focused on answering, scoring, ranking, and HarmonyOS capability display.
- Do not let bonus feature demos block the answer-system mainline.
- Treat real-device signing and acceptance as the next major validation boundary.
- Preserve `main` as the formal delivery branch.
- Do not commit process screenshots unless they are intentionally part of delivery evidence.

## Machine Roles

- Preparation machine: documentation, UI cleanup, simulator development, lightweight debugging, packaging
- Development validation machine: HarmonyOS simulator used for day-to-day development and primary feature verification
- Formal acceptance machine: client-side real device used for final signed installation, acceptance, and evidence capture

## Validation Boundary

- The current developer side still relies on simulator-based development.
- Core workflow has been developed and verified in the HarmonyOS simulator first.
- Real-device-specific HarmonyOS features must be treated as client-side acceptance items unless a local real device becomes available.
- After handoff, issues found on the Mate 60 Pro can be addressed in a follow-up fix round.

## Local Non-Repo Attachments

- `报错.png`
- `甲方真机型号与系统版本截图.jpg`

These are currently local-only process attachments and are not part of the formal repository history.

## Immediate Next Step

- Implement second-stage App-side enhancements first: quiz navigation, early submission, `408` metadata display, training mode, and result analysis.
- Keep validating the second-stage App + backend sync flow.
- Next code milestone, if needed: online wrong-question retry, backend-first final-delivery cleanup that hides local/test-only entries, or a simple backend management UI.
- Track Huawei account one-tap login prerequisites before implementation: real-device signing, AppGallery Connect app, package-name consistency, App ID / client ID, auth configuration, and required SDK/API setup.
