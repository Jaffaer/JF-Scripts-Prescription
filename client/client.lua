local QBCore = exports['qb-core']:GetCoreObject()

local pharmaPed = nil
local pedSpawned = false


-- =========================================================
-- LOAD PED MODEL
-- =========================================================

local function loadModel(model)
    if HasModelLoaded(model) then
        return
    end

    RequestModel(model)

    while not HasModelLoaded(model) do
        Wait(10)
    end
end


-- =========================================================
-- SPAWN PHARMACY PED
-- =========================================================

local function spawnPed()
    if pharmaPed and DoesEntityExist(pharmaPed) then
        return
    end

    loadModel(Config.ped.model)

    pharmaPed = CreatePed(
        0,
        Config.ped.model,
        Config.ped.coords,
        false,
        false
    )

    SetEntityAsMissionEntity(pharmaPed, true, true)
    SetPedFleeAttributes(pharmaPed, 0, false)
    SetBlockingOfNonTemporaryEvents(pharmaPed, true)
    SetEntityInvincible(pharmaPed, true)
    FreezeEntityPosition(pharmaPed, true)

    TaskStartScenarioInPlace(
        pharmaPed,
        Config.ped.idleAnim,
        0,
        false
    )


    -- =====================================================
    -- OX TARGET
    -- =====================================================

    exports.ox_target:addLocalEntity(pharmaPed, {
        {
            name = 'get_medication',
            icon = 'fa-solid fa-prescription-bottle-medical',
            label = 'Get Medication',
            distance = 2.0,
            serverEvent = 'fmjf_prescription_sv:getMeds'
        }
    })

    pedSpawned = true

    SetModelAsNoLongerNeeded(Config.ped.model)
end


-- =========================================================
-- DESPAWN PHARMACY PED
-- =========================================================

local function despawnPed()
    if not pharmaPed then
        return
    end

    if DoesEntityExist(pharmaPed) then

        exports.ox_target:removeLocalEntity(
            pharmaPed,
            'get_medication'
        )

        DeleteEntity(pharmaPed)
    end

    pharmaPed = nil
    pedSpawned = false
end


-- =========================================================
-- CLOSE NUI
-- =========================================================

RegisterNUICallback("hideFrame", function(_, cb)

    SendNUIMessage({
        action = "setVisible",
        data = false,
    })

    SetNuiFocus(false, false)

    cb({})
end)


-- =========================================================
-- SUBMIT PRESCRIPTION
-- =========================================================

RegisterNUICallback("submit", function(data, cb)

    QBCore.Functions.TriggerCallback(
        "fmjf_prescription_sv:createPrescription",
        function(success)

            if success then

                SetNuiFocus(false, false)

                SendNUIMessage({
                    action = "setVisible",
                    data = false,
                })

            end
        end,
        data
    )

    cb({})
end)


-- =========================================================
-- USE PRESCRIPTION PAD
-- =========================================================

RegisterNetEvent(
    "fmjf_prescription_cl:usePad",
    function(name, phone, unixTime)

        SendNUIMessage({
            action = "setupForm",

            data = {
                docInfo = {
                    name = name,
                    phone = phone,
                },

                medInfo = Config.medList,

                unixTime = unixTime
            }
        })

        SetNuiFocus(true, true)
    end
)


-- =========================================================
-- VIEW PRESCRIPTION
-- =========================================================

RegisterNetEvent(
    "fmjf_prescription_cl:usePrescription",
    function(metadata)

        SendNUIMessage({
            action = "setupReadOnly",
            data = metadata,
        })

        SetNuiFocus(true, true)
    end
)


-- =========================================================
-- PLAYER LOADED
-- =========================================================

RegisterNetEvent(
    'QBCore:Client:OnPlayerLoaded',
    function()

        spawnPed()
    end
)


-- =========================================================
-- PLAYER UNLOADED
-- =========================================================

RegisterNetEvent(
    'QBCore:Client:OnPlayerUnload',
    function()

        despawnPed()
    end
)


-- =========================================================
-- RESOURCE START
-- =========================================================

AddEventHandler(
    'onResourceStart',
    function(resourceName)

        if GetCurrentResourceName() ~= resourceName then
            return
        end

        Wait(1000)

        spawnPed()
    end
)


-- =========================================================
-- RESOURCE STOP
-- =========================================================

AddEventHandler(
    'onResourceStop',
    function(resourceName)

        if GetCurrentResourceName() ~= resourceName then
            return
        end

        despawnPed()
    end
)