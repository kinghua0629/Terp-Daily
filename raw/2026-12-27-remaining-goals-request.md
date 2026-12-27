# Request to finish the remaining goals

> 继续完成issue中剩下的goal

(Continue and finish the goals left in the issue.)

Open items in issue 8 on 2026-12-27: daily brief; exam times and deadlines for later terms; next class in a widget; Control Center button; stories in Spotlight; away games as an option; summer terms; library hours on the map; average GPA from PlanetTerp. Waiting for a data source: dining hall menus and live Shuttle-UM buses.

## Probes, 2026-12-27

| Data | Where | Result |
|---|---|---|
| Final exams | registrar.umd.edu, `…/final-exams/spring` and `/fall` | One page per season, with the year in the heading. Spring 2027 equals the bundled table. Fall 2026 has the same structure (80 common courses). |
| Deadlines | registrar.umd.edu deadline page, `?field_academic_terms_target_id=N` | The page's own menu gives the number of each term (447 is Spring 2027, 435 Fall 2026). Spring 2027 equals the 11 bundled dates. |
| Sections | `app.testudo.umd.edu/soc/<term>/sections?courseIds=<course>` | Official and public. Lists Summer 2027, with first and last day for classes that don't run all term. CMSC132 in Spring 2027: 18 sections, identical to umd.io. UNIV100-1208 runs Jan 25 to Mar 10. Fall 2027 is empty. |
| Library hours | lib.umd.edu/visit, block labeled "Library hours for December 27, 2026" | Today's hours for 7 libraries on campus, plus Shady Grove. All closed on this day. |
| Course GPA | planetterp.com API, `course?name=CMSC216` | `average_gpa` 2.56. An unknown course returns 400. |
| Away games | umterps.com calendar, already used | Includes games at neutral sites, such as Norfolk, VA. |
| Dining menus | nutrition.umd.edu | Still times out. |
| Live buses | umd.io `/bus/locations` | Still an error: "Agency parameter a=umd is not valid". Only fixed routes work. |

Apple's on-device model reports `modelNotReady` in the simulator and `deviceNotEligible` on this Mac, so the text of a brief can't be tried here.
