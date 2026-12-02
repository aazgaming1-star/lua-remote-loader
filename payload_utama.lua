script_name("MANZbensin")
script_author("manz")
script_version("2.4")
script_description("Otomatis melepas kunci saat player turun manual, dan otomatis aktif kembali saat naik kendaraan baru")

require("lib.moonloader")
local hasSampEvents, sampev = pcall(require, "samp.events")

-- ================= PENGATURAN =================
local CONFIG = {
    interval_ms      = 25,    -- jeda pengecekan (ms)
    health_penuh     = 1000,  -- health kendaraan selalu dijaga
    ban_anti_pecah   = true,  -- ban tidak bisa pecah
    perbaiki_visual  = false, -- true = bodi penyok ikut diperbaiki
}
-- ==============================================

local aktif = false
local lockedCar = nil
local keluarManual = false

local function pesanChat(teks)
    sampAddChatMessage("{00FF00}[AntiBensin] {FFFFFF}" .. teks, -1)
end

local function amankan(car)
    if not doesVehicleExist(car) then return end

    setCarProofs(car, true, true, true, true, true)

    if getCarHealth(car) < CONFIG.health_penuh then
        setCarHealth(car, CONFIG.health_penuh)
    end

    if CONFIG.ban_anti_pecah then
        setCanBurstCarTires(car, false)
    end

    if CONFIG.perbaiki_visual then
        fixCar(car)
    end

    switchCarEngine(car, true)
end

local function normalkanKendaraan(car)
    if car and doesVehicleExist(car) then
        setCarProofs(car, false, false, false, false, false)
        setCanBurstCarTires(car, true)
    end
end

if hasSampEvents and sampev then
    -- 1. Blokir RPC RemovePlayerFromVehicle dari server (hanya jika player tidak sedang turun manual)
    function sampev.onRemovePlayerFromVehicle()
        if aktif and not keluarManual and isCharInAnyCar(PLAYER_PED) then
            return false
        end
    end

    -- 2. Blokir server yang menggeser posisi player keluar dari mobil
    function sampev.onSetPlayerPos(position)
        if aktif and not keluarManual and (isCharInAnyCar(PLAYER_PED) or (lockedCar and doesVehicleExist(lockedCar))) then
            return false
        end
    end

    -- 3. Blokir server yang menghapus animasi menyetir
    function sampev.onClearPlayerAnimation(playerId)
        if aktif and not keluarManual then
            local _, myId = sampGetPlayerIdByCharHandle(PLAYER_PED)
            if playerId == myId and isCharInAnyCar(PLAYER_PED) then
                return false
            end
        end
    end

    -- 4. Blokir server yang mematikan mesin kendaraan
    function sampev.onSetVehicleParamsEx(vehicleId, params, doors, alarm, lights, bonnet, boot, objective)
        if aktif and not keluarManual and isCharInAnyCar(PLAYER_PED) then
            local myCar = storeCarCharIsInNoSave(PLAYER_PED)
            local ok, myVehId = sampGetVehicleIdByCarHandle(myCar)
            if ok and myVehId == vehicleId then
                params.engine = 1
                return {vehicleId, params, doors, alarm, lights, bonnet, boot, objective}
            end
        end
    end
end

function main()
    while not isSampAvailable() do wait(100) end

    sampRegisterChatCommand("manzbensin", function()
        aktif = not aktif
        if aktif then
            keluarManual = false
            if isCharInAnyCar(PLAYER_PED) then
                lockedCar = storeCarCharIsInNoSave(PLAYER_PED)
            end
            pesanChat("Status: {00FF00}AKTIF {FFFFFF}(Bensin nyala tolol yey gausah main gigi elnino tolol )")
        else
            pesanChat("Status: {FF0000}MATI NJING GLERRY BEGO {FFFFFF}(PENGEN PEJU GLERRY)")
            if isCharInAnyCar(PLAYER_PED) then
                normalkanKendaraan(storeCarCharIsInNoSave(PLAYER_PED))
            end
            normalkanKendaraan(lockedCar)
            lockedCar = nil
            keluarManual = false
        end
    end)

    pesanChat("Berhasil dimuat! Ketik {FFFF00}/manzbensin {FFFFFF}untuk mengaktifkan/mematikan.")

    while true do
        wait(CONFIG.interval_ms)

        if aktif and isPlayerPlaying(PLAYER_HANDLE) then
            -- Deteksi tombol keluar kendaraan ditekan oleh pemain sendiri (Button 15 = Enter/Exit Vehicle di GTA SA)
            -- atau script task karakter sedang keluar mobil secara normal (getScriptTaskStatus / isCharExitingCar)
            if isCharInAnyCar(PLAYER_PED) then
                local car = storeCarCharIsInNoSave(PLAYER_PED)

                -- Cek apakah pemain menekan tombol turun kendaraan (tombol F / Enter di PC atau tombol keluar di Android)
                if isButtonPressed(PLAYER_HANDLE, 15) then
                    keluarManual = true
                    normalkanKendaraan(car)
                    lockedCar = nil
                end

                if not keluarManual and doesVehicleExist(car) then
                    -- Jika naik kendaraan baru, otomatis terapkan proteksi ke kendaraan tersebut
                    if lockedCar ~= car then
                        normalkanKendaraan(lockedCar)
                        lockedCar = car
                    end
                    amankan(car)
                    setCharCanBeKnockedOffBike(PLAYER_PED, true)
                end
            else
                -- Karakter sudah berada di luar kendaraan
                if keluarManual then
                    -- Reset status keluarManual setelah karakter benar-benar keluar agar siap untuk naik kendaraan berikutnya
                    keluarManual = false
                    lockedCar = nil
                elseif lockedCar and doesVehicleExist(lockedCar) then
                    -- Jika karakter di luar BUKAN karena menekan tombol keluar (berarti dikeluarkan paksa oleh server/bug)
                    local px, py, pz = getCharCoordinates(PLAYER_PED)
                    local cx, cy, cz = getCarCoordinates(lockedCar)
                    if getDistanceBetweenCoords3d(px, py, pz, cx, cy, cz) < 15.0 then
                        warpCharIntoCarAsDriver(PLAYER_PED, lockedCar)
                        amankan(lockedCar)
                    else
                        normalkanKendaraan(lockedCar)
                        lockedCar = nil
                    end
                end
            end
        end
    end
end
