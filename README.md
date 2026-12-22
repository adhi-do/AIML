# BootLens

Graphs boot time and process memory on a systemd-based GNU/Linux system.

## 1. Collect data (on the machine you want to analyze)

Sample the running system for 60 seconds:

    sudo sh collect.sh

Or record during boot (90 seconds, every 1 second):

    sudo sh collect.sh install
    sudo reboot
    # wait 2 minutes
    cp /var/log/bootlens.tsv .
    sudo sh collect.sh uninstall

Open `index.html` in a browser and choose the `bootlens.tsv` file.

## 2. Host on GitHub Pages (web upload)

1. Sign in at github.com, create a **public** repository named `bootlens`.
2. Choose **uploading an existing file**, drag in `index.html`, `collect.sh` and `README.md`, then commit.
3. Go to **Settings → Pages**. Under **Build and deployment**, choose **Deploy from a branch**, branch `main`, folder `/ (root)`, and save.
4. After a few minutes the site is at `https://YOUR-USERNAME.github.io/bootlens/`.

## Or with git

    cd bootlens
    git init -b main
    git add index.html collect.sh README.md
    git commit -m "Add BootLens"
    git remote add origin https://github.com/YOUR-USERNAME/bootlens.git
    git push -u origin main

GitHub asks for a personal access token instead of your password. Then do step 3 above.

## Showing your own report on the site (optional)

Copy your report to `report.tsv` and upload it. Anyone can then read your process and service names, so check the file first.

## Limits

- Sampling starts after local filesystems mount, so it does not see the initramfs or the earliest processes.
- Processes that live for less than one interval can be missed.
- The sampler itself uses some CPU and adds its own `sh` process to the results. Uninstall it after measuring.
- "Critical chain" shows likely delays. For more detail: `systemd-analyze plot > boot.svg`.
