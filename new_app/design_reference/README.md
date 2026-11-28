# new_app: design assets for the SomaSawa rebuild

Everything here was extracted from the Figma file "Rafiki Africa - Win24" on 2026-11-28.
Screens, components, style guide frames and icons were exported from Figma itself;
raster images, text content, annotations and style values were read from the local `.fig` copy.
Nothing from the page "Design archive (do not develop this)" is included.

## Layout

| Path | What it holds |
| --- | --- |
| `assets/icons/` | 80 SVG icons from the Style Guide "New icons" section. Named `<filled or unfilled>_<size>_<name>.svg` |
| `assets/images/` | 12 raster images used on the screens: logos, illustrations, sample photos |
| `design_reference/screens/` | 410 screen images at 2x (720 px wide for a 360 dp phone), one folder per Figma section |
| `design_reference/SCREENS.md` | Readable list of every screen image |
| `design_reference/screens_index.json` | For each screen: Figma node id, size, and all text on it |
| `design_reference/ANNOTATIONS.md` | The designers' behaviour notes, grouped by section |
| `design_reference/components/` | 21 component library sheets at 1x (buttons, inputs, cards, lists, bottom sheets) |
| `design_reference/style_guide/` | Style guide frames at 1x: colours, typography, grid, spacing, logos, icons |
| `design_reference/design_tokens.json` | Official colour palette with usage notes, text styles, shadows |
| `design_reference/images_index.json` | Where each raster image is used |

## Screens per section

| Folder | Images |
| --- | --- |
| `01_regular_teacher_s_view` | 202 |
| `02_add_navigate_to_archived_classes` | 8 |
| `03_lead_teacher_home` | 2 |
| `04_lead_teacher_managing_studens` | 16 |
| `05_lead_teacher_managing_teachers_teacher_lists` | 4 |
| `06_lead_teacher_managing_teachers_selected_teacher_s_lesson_plan` | 10 |
| `07_lead_teacher_lesson_off_requests` | 9 |
| `08_lead_teacher_school_report` | 10 |
| `09_lead_teacher_send_notification` | 7 |
| `10_mentor_home` | 5 |
| `11_mentor_manage_students` | 17 |
| `12_mentor_manage_teachers_teacher_lists` | 7 |
| `13_mentor_managing_teachers_selected_teacher_s_lesson_plan` | 1 |
| `14_mentor_lesson_off_requests` | 9 |
| `15_mentor_school_report` | 6 |
| `16_mentor_sending_notification` | 3 |
| `17_program_coordinator_home` | 5 |
| `18_program_coordinator_managing_students` | 9 |
| `19_program_coordinator_managing_teachers_teacher_lists` | 18 |
| `20_program_coordinator_managing_teachers_mentor_lists` | 18 |
| `21_program_coordinator_managing_teachers_creating_an_educator_s_account_i` | 12 |
| `22_program_coordinator_managing_teachers_selected_teacher_s_lesson_plan` | 1 |
| `23_program_coordinator_lesson_off_requests` | 9 |
| `24_program_coordinator_school_report` | 7 |
| `25_program_coordinator_sending_notification` | 3 |
| `26_program_coordinator_add_a_new_school` | 12 |

Counts include state variations of the same screen (empty, typing, error) and bottom sheets.

## Notes for building

- Icons are Material Symbols Rounded (weight 300). In Flutter the `material_symbols_icons`
  package provides the same glyphs, so the SVGs are mainly a reference and a fallback.
- The font is Roboto throughout.
- `assets/` is laid out so it can be used as the Flutter project's asset folder; `design_reference/`
  is reference material and should not be bundled into the app.
- Icons that appear only inside the Android keyboard and status bar mock-ups were not extracted.
