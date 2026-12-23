-- ACREZ HUB loader
-- Untuk game milik sendiri / pengujian yang diizinkan.
-- Ini hanya memuat fitur client; tidak dapat memasang script server.

local URL = "https://raw.githubusercontent.com/rawrrefan-commits/acrez-hub/main/client/ACREZ_Client.lua"

local ok, source = pcall(function()
    return game:HttpGet(URL)
end)

if not ok or type(source) ~= "string" then
    warn("[ACREZ] Gagal mengambil file client dari GitHub.")
    return
end

local compileOK, chunk = pcall(loadstring, source)
if not compileOK or type(chunk) ~= "function" then
    warn("[ACREZ] Gagal memproses script client.")
    return
end

local runOK, err = pcall(chunk)
if not runOK then
    warn("[ACREZ] Error saat menjalankan client:", err)
end
