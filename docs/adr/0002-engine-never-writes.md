# 2. The engine never writes to the project

Scripts rerun at every pause in typing, so running one must be harmless. The engine refuses `write` in live
scripts and returns the text that would be saved. The app writes exactly that text on Apply, after checking that the file
is still the one the preview was made from.

Consequence: what was previewed is what is saved. `.lx` files are different: Run executes them for real, as in a terminal.
