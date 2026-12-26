# Security policy

Only the latest version on `main` gets fixes.

Report a vulnerability privately through GitHub: **Security** tab → **Report a vulnerability**. Do not open a public
issue for it.

The lab database accepts connections without a password. That is on purpose: it publishes no port, holds only the
lesson's own data and is removed at the end. A way to reach it from outside the machine, or a clean-up that removes
something pg-lab did not create, is a vulnerability.
