# Two-minute demo script

For a screen recording on the simulator with the mock API running (`npm start` in `Moneta-Mock-API`). Say only
what is on screen. Do not call it a bank: it is a demo with mock data.

| Time | Show | Say |
|---|---|---|
| 0:00 | Sign-in screen, sign in with the demo account | "Moneta is a banking app I built in SwiftUI. Everything runs against a mock bank API I wrote, so no real money or data." |
| 0:15 | Home: three accounts and the total | "Balances come from the server and are saved on the phone, so they show first next time, even offline." |
| 0:30 | Transactions: scroll, type "blue" in search, open a row | "This list is UIKit inside SwiftUI. I measured it against SwiftUI's List with 10,000 rows. The gap was small, so today I would start with List." |
| 0:55 | Transfer tab: fill a transfer in another currency, tap Review | "The server prices the transfer first. The rate, the fee and the amount that leaves my account are all on this screen." |
| 1:15 | Confirm with Face ID, then the result | "Face ID is tied to this exact amount and recipient. If I change the amount, the confirmation is cancelled." |
| 1:30 | In a terminal: set `lost_response` on the mock, send a transfer | "Here the connection drops after the server took the money. The app does not guess. It asks the server by key, finds the transfer, and does not send it twice." |
| 1:50 | Settings: switch to Arabic | "English and Arabic, with right-to-left layout. Dark mode and large text are covered by snapshot tests." |
| 2:00 | Stop | |

Before recording: check Face ID is enrolled in the simulator (see `docs/TOOLCHAIN.md`), the mock is on a free port, and
nothing in the Transfers flow is left over from a previous run.
