# macOS SSH 서버(Homebrew) 설정 가이드

## 1) Homebrew로 OpenSSH 설치

```bash
brew update
brew install openssh
```

설치 확인:

```bash
$(brew --prefix)/sbin/sshd -V
```

---

## 2) 서버(sshd) 설정 파일/호스트키 확인

- 설정: `$(brew --prefix)/etc/ssh/sshd_config`
- 호스트 키: `$(brew --prefix)/etc/ssh/ssh_host_*`

### 2-1) 호스트 키 새로 만들기

Homebrew 패키지에 빌드 서버에서 만든 호스트 키(주석 `brew@...`)가 들어 있을 수 있다. 같은 패키지를 받은 누구나 가진 키이므로 설치 직후 새로 만든다.

```bash
cd "$(brew --prefix)/etc/ssh"
for f in ssh_host_*_key.pub; do ssh-keygen -lf "$f"; done   # 주석이 brew@... 이면 교체
rm ssh_host_*_key ssh_host_*_key.pub
"$(brew --prefix)/bin/ssh-keygen" -A   # Homebrew ssh-keygen은 $(brew --prefix)/etc/ssh 에 만든다
```

### 2-2) `sshd_config` 작성

```bash
sudo vi "$(brew --prefix)/etc/ssh/sshd_config"
```

#### 포트 (임의로)

```sshconfig
Port 2222
```

#### 호스트키(실제 키 파일 경로로)

```sshconfig
HostKey /opt/homebrew/etc/ssh/ssh_host_ed25519_key
HostKey /opt/homebrew/etc/ssh/ssh_host_rsa_key
```

#### 인증 정책(예시)

```sshconfig
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
PermitRootLogin no
```

#### 접속 계정 제한(선택)

```sshconfig
# AllowUsers your_macos_username
```

설정 검증(정상이면 아무런 출력 없음):

```bash
$(brew --prefix)/sbin/sshd -t -f "$(brew --prefix)/etc/ssh/sshd_config"
```

---

## 3) SSH 서버 자동 실행 등록(launchctl)

> 포트 22는 특권 포트(1024 미만)라서 권한 이슈가 생길 수 있으므로, `2222` 같은 **비권한 포트** 권장

### 3-1) LaunchDaemon plist 생성

#### 1) plist 작성

```bash
sudo vi /Library/LaunchDaemons/homebrew.sshd.plist
```

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
 "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>homebrew.sshd</string>

  <key>ProgramArguments</key>
  <array>
    <string>/opt/homebrew/opt/openssh/sbin/sshd</string>
    <string>-D</string>
    <string>-e</string>
  </array>

  <key>RunAtLoad</key>
  <true/>

  <key>KeepAlive</key>
  <true/>

  <key>StandardOutPath</key>
  <string>/var/log/homebrew.sshd.out</string>
  <key>StandardErrorPath</key>
  <string>/var/log/homebrew.sshd.err</string>
</dict>
</plist>
```

### 3-2) 등록/시작(launchctl)

```bash
sudo launchctl bootstrap system /Library/LaunchDaemons/homebrew.sshd.plist
```

### 3-3) 상태 확인 / 로그 확인

#### 상태 확인

```bash
sudo launchctl print system/homebrew.sshd
```

#### 로그 확인

plist의 `-e`가 접속 기록(IP, 계정 이름, 성공 여부)을 `StandardErrorPath`에 남긴다. 시각은 남지 않는다.

```bash
tail -f /var/log/homebrew.sshd.err
```

`-e` 없이 등록한 plist에는 아래 한 줄로 더하고 3-4대로 재기동한다.

```bash
sudo /usr/libexec/PlistBuddy -c "Add :ProgramArguments: string -e" /Library/LaunchDaemons/homebrew.sshd.plist
```

### 3-4) 설정 변경 후 반영

`sshd_config`를 수정했거나 **`brew upgrade`로 openssh가 업그레이드**된 경우 재기동이 필요.
업그레이드 후 재기동을 빼먹으면 기존 listener가 구 바이너리를 붙잡고 있어 클라이언트에서 `kex_exchange_identification: Connection closed by remote host` 발생.

옛 버전을 지우지 않고 업그레이드하면 재기동할 때까지 기존 listener가 계속 접속을 받는다.

```bash
HOMEBREW_NO_INSTALL_CLEANUP=1 brew upgrade openssh
```

업그레이드가 호스트 키를 새로 만들고 기존 키를 `$(brew --prefix)/var/lib/openssh/host-keys-backup`으로 옮기기도 한다(10.6p2에서 확인). 재기동 전에 `ssh-keygen -lf`로 지문을 확인하고, 바뀌었으면 백업한 키를 되돌린다. 그대로 재기동하면 모든 클라이언트에서 `REMOTE HOST IDENTIFICATION HAS CHANGED`로 접속이 막힌다.

```bash
sudo launchctl bootout system/homebrew.sshd
sudo launchctl bootstrap system /Library/LaunchDaemons/homebrew.sshd.plist
```

`bootout`에서 SSH 연결이 끊길 수 있으므로 Mac 화면이나 원격 데스크톱의 터미널에서 실행한다. `bootstrap`이 `Input/output error`로 실패하면 몇 초 뒤 다시 실행한다.

openssh를 업그레이드했고 colima가 떠 있으면 colima도 재시작한다. colima의 포트 포워더가 Homebrew `ssh`라서, 그대로 두면 macOS 방화벽이 다른 기기에서 컨테이너 포트로 들어오는 연결을 끊는다(`curl: (52) Empty reply from server`, `127.0.0.1`로는 정상).

```bash
colima restart
```

둘 다 재시작하면 macOS 방화벽이 새 `sshd`와 `ssh`를 허용할지 다시 묻는다. 창은 다른 기기에서 처음 연결할 때 Mac 화면에 뜨고, 허용할 때까지 SSH와 컨테이너 포트는 연결만 되고 응답이 없다. Mac 화면이나 원격 데스크톱을 볼 수 있을 때 다른 기기에서 두 포트에 한 번씩 연결해 창을 띄우고 둘 다 허용한다(하나를 허용해야 다음 창이 뜬다).

```bash
/usr/libexec/ApplicationFirewall/socketfilterfw --listapps | grep -A1 "$(basename "$(readlink "$(brew --prefix)/opt/openssh")")"   # 새 버전의 ssh와 sshd가 모두 Allow여야 한다
```

허용한 뒤 옛 버전을 지운다.

```bash
brew cleanup openssh
```

### 3-5) 중지/제거

```bash
sudo launchctl bootout system/homebrew.sshd
```

> 파일까지 지우려면: `rm -f /Library/LaunchDaemons/homebrew.sshd.plist`

---

## 4) 클라이언트 접속 설정 (SSH 키 등록)

### 4-1) 서버 준비 (macOS)

먼저 접속받을 macOS 계정(예: `oneq`)에서 키 저장소를 준비합니다.

```bash
mkdir -p ~/.ssh
chmod 700 ~/.ssh

touch ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

### 4-2) 클라이언트 키 생성 & 등록

1. **키 생성** (이미 있다면 생략 가능)
   ```bash
   ssh-keygen -t ed25519 -C "device_name"
   ```
2. **공개키 내용 복사**
   - Windows: `type $env:USERPROFILE\.ssh\id_ed25519.pub`
   - macOS/Linux: `cat ~/.ssh/id_ed25519.pub`
3. **서버 등록**
   - 복사한 내용을 서버(macOS)의 `~/.ssh/authorized_keys` 파일에 한 줄 추가합니다.

> `ssh-copy-id` 명령어가 있는 환경(Linux 등)에서는 `ssh-copy-id -p 2222 user@host`로 한 번에 등록할 수도 있습니다.

