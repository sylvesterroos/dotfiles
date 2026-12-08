# FortiClient VPN-only on Framework

Framework uses Fortinet's free VPN-only package. Build with `nix build .#forticlient` or `nh os build`. After switching to the new generation, reboot so `forticlient-install.service` can install the payload before the scheduler starts. The installer preserves `/var/lib/forticlient/config.db`, including local VPN profiles.

Fortinet's [CVE-2026-24018 advisory](https://fortiguard.fortinet.com/psirt/FG-IR-26-083) lists FortiClient for Linux 7.4.0 through 7.4.4 as affected and 7.4.5 as the fix; the [7.4.5 release notes](https://docs.fortinet.com/document/forticlient/7.4.5/linux-release-notes/222612/change-log) record the CVE as resolved on 2026-03-10. The free VPN-only agent has no 7.4.5 or 8.0 Linux build, and Fortinet publishes no build-level statement for 7.4.3.5411, so this build cannot be verified as patched. The flaw needs a local unprivileged account to escalate from. A patched client requires the EMS-managed package from the VPN administrator or the paid Standalone Edition.

## Qmobiel SAML

1. Open `qmobiel-vpn` and accept the VPN-only disclaimer if prompted.
2. If a local Qmobiel profile is already present, use it. If it is missing, run `qmobiel-vpn setup` once as your desktop user to import the `Qmobiel` SSL VPN profile for `vpn.qmobiel.nl:10443` with SAML and external browser authentication enabled.
3. Select **Qmobiel → SAML Login**. Sign in with your Microsoft work account and complete MFA in your browser.
4. Check `forticlient vpn status` and verify that an internal hostname resolves and is reachable. Disconnect and check that normal routing and DNS are restored.

Qmobiel must allow unmanaged VPN clients and configure [Microsoft Entra SAML on the FortiGate](https://learn.microsoft.com/en-us/entra/identity/saas-apps/fortigate-ssl-vpn-tutorial), assign your account, and support [external browser login](https://docs.fortinet.com/document/forticlient/7.4.7/ems-administration-guide/748803/using-a-browser-as-an-external-user-agent-for-saml-authentication-in-an-ssl-vpn-connection). If sign-in succeeds but the tunnel does not connect, check `journalctl -b -u forticlient` and confirm the gateway's browser callback settings with the administrator.

## Updating

Resolve the [official Linux x86-64 VPN-only download](https://links.fortinet.com/forticlient/deb/vpnagent), pin the versioned URL and SHA-256, then build and switch to a new generation. Verify the SAML login from a graphical session after reboot.
