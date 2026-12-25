# Share folders with Samba

Share folders of a Linux machine with Windows, Mac and Linux computers on your network, protected by a user and a password.

> To stream media to a TV without login, see [Activate DLNA](dlna.md).

## Quick start

On Ubuntu, with bash-fwk installed (see the [README](../../README.md)) :

```
inst_samba
smbadduser fred
smbaddshare media /srv/media fred
```

Then connect to `//SERVER_IP/media` with the user `fred` (see [Connect](#4-connect)). Get the server IP with `hostname -I`.

## Step by step

### 1. Install

```
inst_samba
```

The service starts immediately, and again at every boot.

### 2. Add a user

```
smbadduser USERNAME
```

It asks for a **Samba password**, which is separate from the Linux password. Run it again to change the password.

A Samba user also needs a Linux account. If there is none, `smbadduser` creates one that can only be used for Samba (no home folder, no shell login).

### 3. Share a folder

```
smbaddshare SHARE_NAME FOLDER_PATH USERNAME [READ_ONLY:no]
```

```
smbaddshare media /srv/media fred         # read & write
smbaddshare archive /srv/archive fred yes # read only
```

- Only `USERNAME` can connect : no guest access
- A missing folder is created and owned by `USERNAME`. The permissions of an existing folder are never changed
- The config is checked before it is applied, and open connections are kept

If `ufw` is active (check with `sudo ufw status`), open the firewall :

```
sudo ufw allow samba
```

### 4. Connect

| From | How |
|---|---|
| Windows | In the Explorer address bar : `\\SERVER_IP\media` |
| Mac | Finder > Go > Connect to Server : `smb://SERVER_IP/media` |
| Linux | See below |

Mount it on Linux :

```
inst cifs-utils
sudo mkdir -p /mnt/media
sudo mount -t cifs //SERVER_IP/media /mnt/media -o username=fred,uid=$(id -u),gid=$(id -g)
```

## Check

On the server :

```
srvstatus smbd                         # service running?
testparm -s                            # config valid? lists the shares
sudo pdbedit -L                        # Samba users
inst smbclient
smbclient //localhost/media -U fred -c ls   # real login
```

## Common changes

Edit the config with `smbconf` (`/etc/samba/smb.conf`), check it with `testparm -s`, then apply it with `smbrestart`.

### Share with several users

Add each user with `smbadduser`, then change these lines of the share :

```
   valid users = fred alice
   force user = fred
```

With `force user`, everyone reads and writes as `fred`, so they can edit each other's files. The files no longer show who created them.

### Stop sharing a folder

Delete its `[SHARE_NAME]` section. The files are kept.

### Remove a user

```
sudo smbpasswd -x USERNAME
```

This removes the Samba access only. The Linux account is kept.

## Stop

```
smbstop
```

The service starts again at the next boot. To keep it off, also run `srvdeactivate smbd` (undo with `srvactivate smbd`).

## Troubleshooting

### `NT_STATUS_LOGON_FAILURE` or password refused

The Samba password is wrong. Set it again with `smbadduser USERNAME`.

### `NT_STATUS_ACCESS_DENIED` when connecting

The user is not in the `valid users` of this share, or has no Samba account (list them with `sudo pdbedit -L`).

### Connected, but can't open or write files

Samba can't give more access than Linux does. Check the folder and all its parents :

```
namei -l /srv/media
```

If the folder should belong to this user :

```
sudo chown -R fred: /srv/media
```

Also check that the share is not `read only = yes`.

### The server is not in the network list

Connect with the IP address as in [Connect](#4-connect) : automatic discovery often doesn't work, mostly on Windows.

### Go back to the previous config

`smbaddshare` saves the config before each change :

```
sudo cp /etc/samba/smb.conf.bak /etc/samba/smb.conf
smbrestart
```

### Read the logs

```
sudo journalctl -u smbd -e
sudo ls /var/log/samba
```

## Commands

| Command | Use |
|---|---|
| `inst_samba` | Install |
| `smbadduser` | Add a user, or change the Samba password |
| `smbaddshare` | Share a folder with a user |
| `smbconf` | Edit the config |
| `smbstart` | Start the service |
| `smbstop` | Stop the service until the next boot |
| `smbrestart` | Restart the service |
| `uninst_samba` | Remove Samba, its config and its users (not your shared files) |
