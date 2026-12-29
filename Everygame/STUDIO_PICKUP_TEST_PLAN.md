# Egg pickup lifecycle Studio test plan

Use a private Studio test session for the owned experience. Open the GUI's Egg
Logs page (entries are selectable) and keep the Developer Console open. Record
the operation ID, egg identifier, state changes, server confirmation,
timeout/cancellation reason, and character cleanup result.

| Case | Setup and action | Expected result |
| --- | --- | --- |
| Successful pickup | Select an available egg, press Go, and let the server accept the prompt. | One operation moves through Moving, AwaitingServerConfirmation, Returning, then Idle. The server-confirmed identifier matches the selected egg and local player; character returns to `(-8, -18, -1506)` and state is restored. |
| First prompt input misses | Suppress the first prompt acceptance in a test-only server configuration, then allow the retry. | The log shows PROMPT_INPUT_SENT, PROMPT_RETRY after 0.6 seconds, then one matching confirmation and return. |
| Rejected pickup | Make the server reject the prompt for a controlled test egg. | No return begins. The operation reports rejection or reaches the confirmation timeout, then cleans up noclip and motion state. |
| Missing confirmation | In a test-only server configuration, accept the pickup but suppress the confirmation event. | Timeout is logged for the current operation; a late event cannot start a return after cleanup. |
| Duplicate confirmation | Have the test server emit the same confirmation twice. | The first confirmation advances to Returning; the duplicate is logged and ignored. |
| Respawn during movement | Reset the character while outbound flight is active. | The operation is cancelled, constraints and connections are removed, and the new character has normal collision and movement state. |
| Disable Autofarm during an operation | Disable Autofarm during outbound movement and again while awaiting confirmation. | Current operation is cancelled; delayed retries and confirmations do not start another movement or restore state over a newer operation. |
| Cancel movement | Cancel an outbound flight through the supported cancellation path. | Flight connection and constraints are removed once; saved character properties are restored once. |
| Consecutive operations | Complete two pickups in a row, including a repeat of the same egg identifier. | Each attempt has a distinct operation ID; callbacks from the first attempt cannot affect the second. |
| Failed return | Use a controlled test condition that prevents the return from reaching its target. | Return failure or timeout is logged, movement is stopped, and character properties are restored. |

This is a test plan, not a report of executed tests. The server pickup handler
and its identifier/event contract must be inspected before running the cases.
