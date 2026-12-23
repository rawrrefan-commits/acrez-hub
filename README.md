# ACREZ HUB — Roblox Studio package

Username GitHub dari screenshot: `rawrrefan-commits`

Paket ini berisi:
- Client ESP untuk game yang kamu miliki / punya izin untuk diuji.
- Floating mobile settings.
- Name, distance, leaderstats, dan box ESP.
- Server hitbox part untuk game milikmu.

## Penting
`loadstring` dari Delta hanya menjalankan kode di sisi client. Itu tidak memberi akses server.
Karena itu, hitbox server di `server/ACREZ_ServerHitbox.server.lua` harus dipasang di Roblox Studio
pada game milikmu. Script ini bukan anti-ban dan tidak bisa menjamin deteksi pemain di luar
jangkauan replikasi / StreamingEnabled.

## Pasang di Roblox Studio (game milikmu)
1. Buka Roblox Studio.
2. Masukkan `server/ACREZ_ServerHitbox.server.lua` ke `ServerScriptService`.
3. Masukkan `client/ACREZ_Client.lua` ke `StarterPlayer > StarterPlayerScripts`.
4. Publish dan tes di server pribadi.

## GitHub
Buat repository Public bernama `acrez-hub`.
Upload isi folder ini, bukan folder ZIP-nya.
File client raw URL:
`https://raw.githubusercontent.com/rawrrefan-commits/acrez-hub/main/client/ACREZ_Client.lua`

Loader hanya cocok untuk executor yang mengizinkan HttpGet/loadstring, dan tetap hanya menjalankan
fitur client. Jangan gunakan untuk menghindari aturan atau mengganggu game orang lain.
