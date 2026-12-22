# 3. One process per request

Each preview starts Python, answers and exits. Starting takes well under a tenth of a second, so a long-lived server would add
sessions, restarts and shared state for no visible gain.

Consequence: an endless loop is stopped by killing its process, and one request cannot affect the next.
