# Activate DLNA

Stream videos, music and pictures from a Linux machine to the TVs, consoles and players of your local network, using [MiniDLNA](https://sourceforge.net/projects/minidlna/).

> **DLNA has no login.** Anyone on your network can see and play what you share. For private folders, use Samba instead (`smbaddshare`).

## Quick start

On Ubuntu, with bash-fwk installed (see the [README](../../README.md)) :

```
inst_minidlna
dlnaaddfolder /srv/media
```

The 2nd command prints the address of the status page, e.g. `http://192.168.1.10:8200`. Your server should now appear in the media sources of your TV.

## Step by step

### 1. Install

```
inst_minidlna
```

The service starts immediately, and again at every boot.

### 2. Share your folders

```
dlnaaddfolder FOLDER_PATH [MEDIA_TYPE]
```

Run it once per folder. The folder must already exist. Without `MEDIA_TYPE`, all media types are shared.

| MEDIA_TYPE | Shares |
|---|---|
| `A` | Audio |
| `V` | Video |
| `P` | Pictures |
| `PV` | Pictures and video |

```
dlnaaddfolder /srv/movies V
dlnaaddfolder /srv/music A
```

### 3. Open the firewall

Only if `ufw` is active (check with `sudo ufw status`) :

```
sudo ufw allow 8200/tcp   # streaming & status page
sudo ufw allow 1900/udp   # lets devices discover the server
```

### 4. Check

Open the status page printed by `dlnaaddfolder` : it shows the number of audio, video and image files found. Use the IP address, because MiniDLNA rejects host names with `400 Bad Request`.

Then open the media sources (or "Inputs") of your TV and select the server.

## Settings

Edit the config with `dlnaconf` (`/etc/minidlna.conf`), then apply it with `dlnarestart`.

| Setting | Use |
|---|---|
| `friendly_name=Living room` | Name shown on the TV |
| `network_interface=eth0` | Only serve this network interface |
| `media_dir=V,/srv/movies` | A shared folder. Delete the line to stop sharing it |

New files are detected automatically.

## Stop

```
dlnastop
```

The service starts again at the next boot. To keep it off, also run `srvdeactivate minidlna` (undo with `srvactivate minidlna`).

## Troubleshooting

### `User 'minidlna' can't read ...`

The service runs as the Linux user `minidlna`, which must be able to open the folder **and all its parents**. This is common under `/home`. Find which level blocks it :

```
namei -l /home/fred/Videos
```

Then either move the media to `/srv`, or give access to this user only :

```
inst acl
sudo setfacl -m u:minidlna:x /home/fred
sudo setfacl -R -m u:minidlna:rX,d:u:minidlna:rX /home/fred/Videos
```

### The TV doesn't see the server

- Check that the service is running : `srvstatus minidlna`
- Check the firewall (step 3)
- Connect both to the same network : a guest Wi-Fi or a VPN usually blocks discovery
- Restart the TV's media app, then run `dlnarestart`

### Files are missing

- Check the count on the status page : scanning a large folder takes time
- Check the `MEDIA_TYPE` of the folder with `dlnaconf`
- Rebuild the library from scratch (your media files are not touched) :

```
dlnastop
sudo rm /var/cache/minidlna/files.db
dlnastart
```

### A file is listed but doesn't play

MiniDLNA sends files as they are, without converting them : the TV must support the format.

### Read the logs

```
sudo journalctl -u minidlna -e
```

## Commands

| Command | Use |
|---|---|
| `inst_minidlna` | Install |
| `dlnaaddfolder` | Share a folder and restart the service |
| `dlnaconf` | Edit the config |
| `dlnastart` | Start the service |
| `dlnastop` | Stop the service until the next boot |
| `dlnarestart` | Restart the service |
| `uninst_minidlna` | Remove MiniDLNA and its config (not your media files) |

`dlnaaddfolder` saves the previous config as `/etc/minidlna.conf.bak`.
