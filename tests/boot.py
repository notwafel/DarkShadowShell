#!/usr/bin/env python3
"""rice-boot on computers made of files: Arch, Fedora and Ubuntu, with GRUB, systemd-boot, Limine, rEFInd and one-file kernels, some with
Windows beside them. What is not this system's stays letter for letter, a failed build leaves everything as it was, "off" takes it all back"""
import importlib.machinery
import importlib.util
import json
import os
import subprocess
import sys
import tempfile
import types

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
ME = root + "/bin/rice-boot"
home = tempfile.mkdtemp(prefix="boot-home-")
os.makedirs(home + "/.config/rice")

OK = "#!/bin/sh\necho \"$(basename \"$0\") $*\" >> \"$RICE_BOOT_ROOT/ran\"\n"
IMG = OK + "for a in \"$@\"; do case \"$a\" in *.img) [ -e \"$RICE_BOOT_ROOT/bad-try\" ] && exit 1; head -c 200000 /dev/zero > \"$a\"; exit 0 ;; esac; done\n[ -e \"$RICE_BOOT_ROOT/bad-build\" ] && { rm \"$RICE_BOOT_ROOT/bad-build\"; exit 1; }\nexit 0\n"
WIN = "title Windows 11\nefi /EFI/Microsoft/Boot/bootmgfw.efi\n"
HOOKS = "# HOOKS=(base udev)\nMODULES=()\nHOOKS=(base systemd autodetect microcode modconf kms keyboard sd-vconsole block sd-encrypt filesystems fsck)\n"
GRUB = """set default="0"
### BEGIN /etc/grub.d/10_linux ###
menuentry 'Arch Linux' {
\tlinux\t/vmlinuz-linux root=UUID=aa rw  loglevel=3 quiet
\tinitrd\t/initramfs-linux.img
}
menuentry 'Arch Linux, recovery' {
\tlinux\t/vmlinuz-linux root=UUID=aa rw single
}
### END /etc/grub.d/10_linux ###
### BEGIN /etc/grub.d/30_os-prober ###
menuentry 'Windows Boot Manager' {
\tchainloader /EFI/Microsoft/Boot/bootmgfw.efi
}
menuentry 'Other Linux' {
\tlinux /boot/vmlinuz-6 root=UUID=bb ro
}
### END /etc/grub.d/30_os-prober ###
"""


class Pc:
    def __init__(self, ids, tools, files, line="root=UUID=aa rw quiet"):
        self.r = tempfile.mkdtemp(prefix="boot-")
        self.env = dict(os.environ, RICE_BOOT_ROOT=self.r, HOME=home, PYTHONDONTWRITEBYTECODE="1")
        base = {"/etc/os-release": 'ID="%s"\nID_LIKE="%s"\n' % ids, "/proc/cmdline": line + "\n", "/usr/lib/plymouth/script.so": "", "/usr/share/plymouth/themes/bgrt/bgrt.plymouth": "x",
                "/usr/share/plymouth/plymouthd.defaults": "[Daemon]\nTheme=bgrt\n", "/boot/initramfs-linux.img": "x" * 1000, "/var/tmp/.k": ""}
        if "arch" in ids[0] + ids[1]:                    # its Plymouth brings the hook, its kernels a preset
            base.update({"/usr/lib/initcpio/install/plymouth": "build() { :; }", "/etc/mkinitcpio.d/linux.preset": "PRESETS=('default')\n"} if "mkinitcpio" in tools else {})
        for p, t in {**base, **files}.items():
            os.makedirs(os.path.dirname(self.r + p), exist_ok=True)
            with open(self.r + p, "w") as f:
                f.write(t)
        for t in ["plymouthd"] + tools:
            p = self.r + "/usr/bin/" + t
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "w") as f:
                f.write(IMG if t in ("mkinitcpio", "dracut", "mkinitramfs", "update-initramfs", "limine-mkinitcpio") else OK)
            os.chmod(p, 0o755)
        self.was = self.all()

    def all(self):
        o = {}
        for d, _, fs in os.walk(self.r):
            for f in fs:
                p = os.path.join(d, f)
                k = p[len(self.r):]
                if not k.startswith(("/usr/bin", "/ran", "/bad-", "/var/lib/darkshadow-boot")):
                    with open(p) as h:
                        o[k] = h.read() if k.endswith((".conf", ".cfg", "grub", "limine", "cmdline", ".preset")) else "file"
        return o

    def run(self, *a):
        return subprocess.run([sys.executable, ME, *a], env=self.env, capture_output=True, text=True, timeout=60)

    def ran(self):
        try:
            with open(self.r + "/ran") as f:
                return [ln.split(" ")[0] for ln in f.read().splitlines()]
        except OSError:
            return []

    def on(self, last="DONE"):
        r = self.run("on", "atom")
        assert r.returncode == 0 and r.stdout.strip().splitlines()[-1] == last, r.stdout + r.stderr
        now = self.all()
        return {k: (self.was.get(k), v) for k, v in now.items() if self.was.get(k) != v and "/themes/darkshadow/" not in k}

    def off(self):
        r = self.run("off")
        assert r.returncode == 0 and "DONE" in r.stdout, r.stdout + r.stderr
        assert self.all() == self.was, {k: (self.was.get(k), v) for k, v in self.all().items() if self.was.get(k) != v}
        assert not os.path.exists(self.r + "/var/lib/darkshadow-boot")


# Arch, systemd-boot, Windows and another Linux beside it
pc = Pc(("arch", ""), ["mkinitcpio"], {"/etc/mkinitcpio.conf": HOOKS, "/etc/mkinitcpio.d/linux.preset": "PRESETS=('default')\ndefault_image=\"/boot/initramfs-linux.img\"\n",
        "/boot/loader/entries/arch.conf": "title Arch\nlinux /vmlinuz-linux\ninitrd /initramfs-linux.img\noptions root=UUID=aa rw quiet\n",
        "/boot/loader/entries/other.conf": "title Other\nlinux /vmlinuz\noptions root=UUID=bb rw\n", "/boot/loader/entries/win.conf": WIN})
st = json.loads(pc.run("state").stdout)
assert (st["tool"], st["loader"], st["why"], st["on"]) == ("mkinitcpio", "systemd-boot", "", False), st
c = pc.on()
assert set(c) == {"/etc/mkinitcpio.conf", "/etc/plymouth/plymouthd.conf", "/boot/loader/entries/arch.conf"}, set(c)
assert "HOOKS=(base systemd plymouth autodetect" in c["/etc/mkinitcpio.conf"][1] and "# HOOKS=(base udev)\n" in c["/etc/mkinitcpio.conf"][1]
assert c["/boot/loader/entries/arch.conf"][1].endswith("options root=UUID=aa rw quiet splash\n"), c["/boot/loader/entries/arch.conf"][1]
assert pc.ran() == ["mkinitcpio", "mkinitcpio"], "once to try, once for real"
assert json.loads(pc.run("state").stdout)["on"] is True
pc.run("on", "orbit")                                    # another style on top of it: still one way back
pc.off()

# the same with GRUB: the hooks are in a file of conf.d, over a few lines
hk = "HOOKS=(\n  base udev\n  autodetect modconf block encrypt filesystems\n)\n"
pc = Pc(("cachyos", "arch"), ["mkinitcpio", "grub-script-check"], {"/etc/mkinitcpio.conf": HOOKS, "/etc/mkinitcpio.conf.d/my.conf": hk, "/etc/default/grub": 'GRUB_TIMEOUT=5\nGRUB_CMDLINE_LINUX_DEFAULT="loglevel=3 quiet"\n', "/boot/grub/grub.cfg": GRUB})
c = pc.on()
assert set(c) == {"/etc/mkinitcpio.conf.d/my.conf", "/etc/plymouth/plymouthd.conf", "/etc/default/grub", "/boot/grub/grub.cfg"}, set(c)
assert "base udev plymouth\n  autodetect" in c["/etc/mkinitcpio.conf.d/my.conf"][1]
assert 'GRUB_CMDLINE_LINUX_DEFAULT="loglevel=3 quiet splash"' in c["/etc/default/grub"][1]
a, b = (x.splitlines() for x in c["/boot/grub/grub.cfg"])
assert [(x, y) for x, y in zip(a, b) if x != y] == [("\tlinux\t/vmlinuz-linux root=UUID=aa rw  loglevel=3 quiet", "\tlinux\t/vmlinuz-linux root=UUID=aa rw  loglevel=3 quiet splash")] and len(a) == len(b), "one line, nothing else"
pc.off()
# a new kernel wrote the menu again in between: only our word goes
pc.on()
with open(pc.r + "/boot/grub/grub.cfg", "a") as f:
    f.write("# new\n")
pc.was["/boot/grub/grub.cfg"] += "# new\n"
pc.off()

# a build that fails: first the trial, then the real one
for bad in ("bad-try", "bad-build"):
    open(pc.r + "/" + bad, "w").close()
    if os.path.exists(pc.r + "/ran"):
        os.remove(pc.r + "/ran")
    r = pc.run("on", "atom")
    assert r.returncode == 1 and r.stdout.strip().splitlines()[-1].startswith("STOP ") or "STOP " in r.stdout, r.stdout
    left = {k: v for k, v in pc.all().items() if "/themes/darkshadow/" not in k}
    assert left == pc.was, (bad, {k for k in left if left[k] != pc.was.get(k)})
    assert pc.ran().count("mkinitcpio") == (1 if bad == "bad-try" else 3), (bad, pc.ran())
    assert not os.path.exists(pc.r + "/var/lib/darkshadow-boot/state.json")
    if bad == "bad-try":
        os.remove(pc.r + "/" + bad)

# one-file kernels (UKI), Limine with its own tool, plain Limine, rEFInd
pc = Pc(("arch", ""), ["mkinitcpio"], {"/etc/mkinitcpio.conf": HOOKS, "/etc/mkinitcpio.d/linux.preset": 'default_uki="/efi/EFI/Linux/arch.efi"\n', "/etc/kernel/cmdline": "# mine\nroot=UUID=aa rw\n"}, "root=UUID=aa rw")
assert pc.on()["/etc/kernel/cmdline"][1] == "# mine\nroot=UUID=aa rw quiet splash\n"
pc.off()
pc = Pc(("cachyos", "arch"), ["mkinitcpio", "limine-mkinitcpio"], {"/etc/mkinitcpio.conf": HOOKS, "/etc/default/limine": 'KERNEL_CMDLINE[default]+="quiet nowatchdog rw root=UUID=aa"\n', "/boot/limine.conf": "/Windows\n  protocol: efi\n"})
c = pc.on()
assert c["/etc/default/limine"][1] == 'KERNEL_CMDLINE[default]+="quiet nowatchdog rw root=UUID=aa splash"\n' and "/boot/limine.conf" not in c and pc.ran()[-1] == "limine-mkinitcpio"
pc.off()
lim = "/Arch\n  protocol: linux\n  path: boot():/vmlinuz-linux%s\n  cmdline: root=UUID=aa rw\n/Other\n  cmdline: root=UUID=bb rw\n/Windows\n  protocol: efi\n  path: boot():/EFI/Microsoft/Boot/bootmgfw.efi\n"
pc = Pc(("arch", ""), ["mkinitcpio"], {"/etc/mkinitcpio.conf": HOOKS, "/boot/limine.conf": lim % ""}, "root=UUID=aa rw")
assert pc.on()["/boot/limine.conf"][1] == (lim % "").replace("root=UUID=aa rw", "root=UUID=aa rw quiet splash")
pc.off()
pc = Pc(("arch", ""), ["mkinitcpio"], {"/etc/mkinitcpio.conf": HOOKS, "/boot/refind_linux.conf": '"Boot with standard options"  "root=UUID=aa rw"\n"Boot to single-user mode"    "root=UUID=aa rw single"\n'}, "root=UUID=aa rw")
assert pc.on()["/boot/refind_linux.conf"][1] == '"Boot with standard options"  "root=UUID=aa rw quiet splash"\n"Boot to single-user mode"    "root=UUID=aa rw single"\n'
pc.off()

# Fedora says "rhgb" already: its boot loader is left alone. A loader it does not know: you are told
pc = Pc(("fedora", ""), ["dracut", "grubby"], {"/boot/loader/entries/f.conf": "title F\nlinux /v\noptions root=UUID=aa rhgb quiet\n"}, "root=UUID=aa ro rhgb quiet")
assert set(pc.on()) == {"/etc/plymouth/plymouthd.conf", "/etc/dracut.conf.d/90-darkshadow-boot.conf"} and "grubby" not in pc.ran()
pc.off()
pc = Pc(("void", ""), ["dracut"], {}, "root=UUID=aa ro")
pc.on("HAND")
pc.off()

# a preset of a kernel that is long gone: mkinitcpio -P ends with an error every time, and the pictures that matter are there
PRE = OK + """R="$RICE_BOOT_ROOT"; img=; k=; skip=; all=
while [ $# -gt 0 ]; do case "$1" in -g) img=$2; shift ;; -k) k=$2; shift ;; -S) skip="$skip $2"; shift ;; -P) all=1 ;; esac; shift; done
[ -n "$all" ] && { [ -e "$R/bad-full" ] && echo "==> ERROR: No space left on device"; echo "==> ERROR: specified kernel image does not exist: '/boot/vmlinuz-old'"; exit 1; }
[ "$k" = /boot/vmlinuz-old ] && { echo "==> ERROR: specified kernel image does not exist: '/boot/vmlinuz-old'"; exit 1; }
head -c 200000 /dev/zero > "$img"
"""
pc = Pc(("arch", ""), ["mkinitcpio"], {"/etc/mkinitcpio.conf": HOOKS, "/etc/mkinitcpio.d/linux.preset": "PRESETS=('default')\nALL_kver=/boot/vmlinuz-linux\ndefault_image=/boot/initramfs-linux.img\n",
        "/etc/mkinitcpio.d/old.preset": "PRESETS=('default' 'fallback')\nALL_kver=/boot/vmlinuz-old\nfallback_options='-S autodetect'\n"}, "root=UUID=aa rw splash")
with open(pc.r + "/usr/bin/mkinitcpio", "w") as f:
    f.write(PRE)
pc.on()
pc.off()
# ... but a new error counts, and it is the one that you are told; the log says on what computer it was
open(pc.r + "/bad-full", "w").close()
r = pc.run("on", "atom")
assert r.returncode == 1 and "WHY No space left on device\nSTOP The boot picture could not be built" in r.stdout, r.stdout
with open(home + "/.cache/rice/boot/log") as f:
    assert f.readline().startswith("DarkShadowShell ?, arch, kernel ")

# Gentoo: its Plymouth has no hook for mkinitcpio, and mkinitcpio has no presets. Both are made up for, and "off" leaves none of it
KV = os.uname().release
# as mkinitcpio does it: an unknown hook is an error, an error of any kind ends in 1 although the image is written
GEN = OK + """R="$RICE_BOOT_ROOT"; skip=; img=; conf="$(grep -h '^HOOKS=' "$R/etc/mkinitcpio.conf")"
while [ $# -gt 0 ]; do case "$1" in -g) img=$2; shift ;; -S) skip="$skip $2"; shift ;; -P) echo "==> ERROR: No presets found in /etc/mkinitcpio.d"; exit 1 ;; esac; shift; done
n=0; [ -e "$R/bad-module" ] && { echo "==> ERROR: module not found: 'ntfs3'"; n=1; }
case "$conf" in *plymouth*) case "$skip" in *plymouth*) ;; *) [ -e "$R/etc/initcpio/install/plymouth" ] || { echo "==> ERROR: Hook 'plymouth' cannot be found"; n=1; }
  [ -e "$R/bad-hook" ] && { echo "==> ERROR: binary not found: 'plymouthd'"; n=1; } ;; esac ;; esac
head -c 200000 /dev/zero > "$img"; echo "$conf" >> "$img"; exit $n
"""
LS = "#!/bin/sh\ncase \"$1\" in *dracut*) echo usr/lib/dracut ;; *old-name*) printf 'buildconfig\\nusr/lib/modules/%s/kernel\\n' ;; *) echo buildconfig ;; esac\n" % KV


def gentoo(more=None, hooks=HOOKS.replace("systemd", "udev"), images=("/boot/initramfs-%s.img" % KV,), systemd=True):
    pc = Pc(("gentoo", ""), [], {"/etc/mkinitcpio.conf": hooks, "/usr/lib/modules/%s/modules.dep" % KV: "", "/lib/modules/5.0-gentoo/modules.dep": "", "/etc/default/grub": 'GRUB_CMDLINE_LINUX_DEFAULT=""\n',
            "/boot/grub/grub.cfg": GRUB, **{i: "x" * 1000 for i in images}, **({"/run/systemd/system/x": ""} if systemd else {}), **(more or {})})
    os.remove(pc.r + "/boot/initramfs-linux.img")
    for t, x in (("mkinitcpio", GEN), ("lsinitcpio", LS)):
        with open(pc.r + "/usr/bin/" + t, "w") as f:
            f.write(x)
        os.chmod(pc.r + "/usr/bin/" + t, 0o755)
    pc.was = pc.all()
    return pc


def big(pc, p):
    with open(pc.r + p, "rb") as f:
        b = f.read()
    return b"plymouth" in b


here, old = "/boot/initramfs-%s.img" % KV, "/boot/initramfs-5.0-gentoo.img"
pc = gentoo(images=(here, old, "/boot/initramfs-dracut-5.0-gentoo.img"))
assert any("hook itself" in ln for ln in pc.run("plan").stdout.splitlines()), pc.run("plan").stdout
c = pc.on()
assert set(c) == {"/etc/mkinitcpio.conf", "/etc/plymouth/plymouthd.conf", "/etc/default/grub", "/boot/grub/grub.cfg", "/etc/initcpio/install/plymouth", "/etc/initcpio/hooks/plymouth"}, set(c)
assert big(pc, here) and big(pc, old) and not big(pc, "/boot/initramfs-dracut-5.0-gentoo.img"), "both kernels, and not the image that dracut made"
for f in ("install", "hooks"):
    assert subprocess.run(["bash", "-n", pc.r + "/etc/initcpio/%s/plymouth" % f]).returncode == 0
assert not [f for f in os.listdir(pc.r + "/boot") if "darkshadow" in f]
pc.off()
assert not big(pc, here) and not big(pc, old)
# an image with a name of its own; a module that this kernel does not have (mkinitcpio says 1 every time, also before us)
pc = gentoo(images=("/boot/old-name/initrd",))
open(pc.r + "/bad-module", "w").close()
pc.on()
assert big(pc, "/boot/old-name/initrd")
pc.off()
# an error that only Plymouth brings: nothing changed, and it says which
pc = gentoo()
open(pc.r + "/bad-module", "w").close()
open(pc.r + "/bad-hook", "w").close()
r = pc.run("on", "atom")
assert r.returncode == 1 and "WHY binary not found: 'plymouthd'\nSTOP " in r.stdout and {k: v for k, v in pc.all().items() if "/themes/darkshadow/" not in k} == pc.was and not big(pc, here), r.stdout
# told beforehand, nothing touched: no image of this kernel, /boot not mounted, OpenRC without its part, Plymouth without systemd
for k, pc in {"did not find the file": gentoo(images=("/boot/initramfs-4.4.img",)), "/boot partition is not mounted": gentoo({"/etc/fstab": "UUID=1 /boot vfat noauto 0 2\n", "/proc/mounts": "/dev/a / ext4 rw 0 0\n"}),
              "plymouth-openrc-plugin": gentoo(systemd=False), "USE flag systemd": gentoo(hooks=HOOKS)}.items():
    r = pc.run("on", "atom")
    assert r.returncode == 1 and k in r.stdout and pc.all() == pc.was and pc.ran() == [], (k, r.stdout, r.stderr)
pc = gentoo({"/usr/lib64/rc/plugins/plymouth.so": ""}, systemd=False)
pc.on()
pc.off()

# where it keeps its hands off
no = {
    "nixos": Pc(("nixos", ""), [], {}),
    "booster": Pc(("arch", ""), ["booster"], {}),
    "check sums": Pc(("arch", ""), ["mkinitcpio"], {"/etc/mkinitcpio.conf": HOOKS, "/boot/limine.conf": lim % ("#" + "a1" * 32)}),
    "hooks": Pc(("arch", ""), ["mkinitcpio"], {"/etc/mkinitcpio.conf": "HOOKS=$MINE\n"}),
    "dracut on Arch": Pc(("arch", ""), ["dracut"], {}),
}
for k, pc in no.items():
    r = pc.run("on", "atom")
    assert r.returncode == 1 and r.stdout.startswith("STOP ") and pc.all() == pc.was and pc.ran() == [], (k, r.stdout, r.stderr)

# a boot partition that is full
ld = importlib.machinery.SourceFileLoader("boot", ME)
os.environ["RICE_BOOT_ROOT"] = pc.r
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("boot", ld))
ld.exec_module(m)
real = os.statvfs
os.statvfs = lambda p: types.SimpleNamespace(f_bavail=10, f_frsize=1048576)
try:
    m.room(20 * 2 ** 20)
    raise AssertionError("no room, and it did not stop")
except m.Stop:
    pass
os.statvfs = real
m.room(1000)

# a theme from the web: only pictures and its script, and it looks for them where they are now
t = tempfile.mkdtemp()
for f, x in {"nice.plymouth": "[Plymouth Theme]\nModuleName=script\n[script]\nImageDir=/usr/share/plymouth/themes/x\nScriptFile=/usr/share/plymouth/themes/x/nice.script\n", "nice.script": "x", "a.png": "p", "install.sh": "rm -rf /"}.items():
    with open(t + "/" + f, "w") as h:
        h.write(x)
os.symlink("/etc/passwd", t + "/b.png")
pc = Pc(("fedora", ""), ["dracut"], {}, "root=UUID=aa rhgb")
assert pc.run("own", t).returncode == 0
r = pc.run("on")
d = pc.r + "/usr/share/plymouth/themes/nice"
assert "DONE" in r.stdout and sorted(os.listdir(d)) == [".darkshadow", "a.png", "nice.plymouth", "nice.script"], r.stdout + r.stderr
with open(d + "/nice.plymouth") as f:
    assert "ImageDir=/usr/share/plymouth/themes/nice\nScriptFile=/usr/share/plymouth/themes/nice/nice.script\n" in f.read()

# every style: its script is whole, every picture it asks for is there, it is small, and Settings has the same ones
import re  # noqa: E402
with open(root + "/quickshell/rice-settings/BootPage.qml") as f:
    assert tuple(re.findall(r'\{ k: "(\w+)", n: "', f.read())) == m.STYLES
for st in m.STYLES[:-1]:
    r = subprocess.run([sys.executable, ME, "draw", st], env=dict(os.environ, HOME=home, RICE_BOOT_ROOT=""), capture_output=True, text=True, timeout=120)
    assert r.returncode == 0, r.stderr
    d = r.stdout.strip()
    with open(d + "/darkshadow.script") as f:
        t = f.read()
    assert not re.search(r"@[A-Z]+@", t) and t.count("{") == t.count("}") and t.count("(") == t.count(")"), st
    have = os.listdir(d)
    for a in re.findall(r'(?:put|Image|ground)\("(\w+?)(?:"\s*\+[^"]*"|)(?:\.png)"', t):
        assert a + ".png" in have or a + "0.png" in have, (st, a)
    assert sum(os.path.getsize(d + "/" + f) for f in have) < 2 * 2 ** 20, st
# V9.8.8: nothing loads a whole row of pictures before the first one is shown (the system waits for that, seconds with a video)
for st in ("own", "morph"):
    t = m.script(st, m.conf(), COUNT=100, EVERY=4, SIZE=45)
    assert not re.search(r"for \([^)]*100[^)]*\)[^\n]*(put|Image|fit)\(", t), st
    assert "@" not in t.split("# ----------")[-1], st
print("boot: ok")
