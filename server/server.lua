local QBCore = exports['qb-core']:GetCoreObject()

local function hasJobPerms(playerJob)
    for i = 1, #Config.jobs do
        if playerJob.name == Config.jobs[i].job
            and playerJob.grade.level >= Config.jobs[i].minGrade then
            return true
        end
    end

    return false
end

local function hasExpired(startTime)
    if not startTime then
        return true
    end

    local timeElapsed = os.time() - startTime

    return timeElapsed > Config.expireTime * 60 * 60
end

local function notify(source, message, notifyType)
    TriggerClientEvent('ox_lib:notify', source, {
        type = notifyType or 'inform',
        description = message
    })
end


-- =========================================================
-- PRESCRIPTION PAD
-- =========================================================

exports.ox_inventory:registerHook('createItem', function(payload)
    if payload.item.name ~= 'prescriptionpad' then
        return
    end
end)


-- =========================================================
-- USE PRESCRIPTION PAD
-- =========================================================

exports('fmjf_prescriptionpad', function(event, item, inventory, slot, data)

    if event ~= 'usingItem' then
        return
    end

    local source = inventory.id
    local Player = QBCore.Functions.GetPlayer(source)

    if not Player then
        return
    end

    if not hasJobPerms(Player.PlayerData.job) then
        notify(
            source,
            "You don't have the right job or high enough grade to do this",
            'error'
        )

        return false
    end

    local playerName =
        Config.namePrefix ..
        Player.PlayerData.charinfo.firstname ..
        " " ..
        Player.PlayerData.charinfo.lastname

    TriggerClientEvent(
        "fmjf_prescription_cl:usePad",
        source,
        playerName,
        Player.PlayerData.charinfo.phone,
        os.time()
    )
end)


-- =========================================================
-- USE PRESCRIPTION
-- =========================================================

exports('fmjf_prescription', function(event, item, inventory, slot, data)

    if event ~= 'usingItem' then
        return
    end

    local source = inventory.id
    local Player = QBCore.Functions.GetPlayer(source)

    if not Player then
        return
    end

    local metadata = item.metadata

    if not metadata then
        return
    end

    if not metadata.docInfo
        or not metadata.formInfo
        or not metadata.unixTime then

        return
    end

    if hasExpired(metadata.unixTime) then

        notify(
            source,
            "This prescription is expired and has been removed",
            'error'
        )

        exports.ox_inventory:RemoveItem(
            source,
            'prescription',
            1,
            metadata,
            slot
        )

        return
    end

    local medicationLabel = metadata.formInfo.medication

    for i = 1, #Config.medList do
        if metadata.formInfo.medication == Config.medList[i].item then
            medicationLabel = Config.medList[i].label
            break
        end
    end

    local prescriptionData = {
        docInfo = metadata.docInfo,
        formInfo = metadata.formInfo,
        unixTime = metadata.unixTime
    }

    prescriptionData.formInfo.medication = medicationLabel

    TriggerClientEvent(
        "fmjf_prescription_cl:usePrescription",
        source,
        prescriptionData
    )
end)


-- =========================================================
-- USE MEDICATION
-- =========================================================

local function useMedication(event, item, inventory, slot, data)
    if event ~= 'usingItem' then
        return
    end

    local source = inventory.id
    local Player = QBCore.Functions.GetPlayer(source)

    if not Player then
        return
    end

    local metadata = item.metadata

    if not metadata or not metadata.dosage then
        return
    end

    local dosage = tonumber(metadata.dosage)

    if not dosage then
        return
    end

    if dosage <= 1 then

        exports.ox_inventory:RemoveItem(
            source,
            item.name,
            1,
            metadata,
            slot
        )

        notify(
            source,
            "You take the last dose of your medication",
            'success'
        )

    else

        local newDosage = dosage - 1

        exports.ox_inventory:SetMetadata(
            source,
            slot,
            'dosage',
            newDosage
        )

        notify(
            source,
            "You take your medication and have " ..
            newDosage ..
            " dose(s) left",
            'success'
        )
    end
end


-- =========================================================
-- MEDICATION EXPORTS
-- =========================================================

exports('fmjf_amoxicillin', function(event, item, inventory, slot, data)
    return useMedication(event, item, inventory, slot, data)
end)

exports('fmjf_hydromorphone', function(event, item, inventory, slot, data)
    return useMedication(event, item, inventory, slot, data)
end)

exports('fmjf_oxycodone', function(event, item, inventory, slot, data)
    return useMedication(event, item, inventory, slot, data)
end)

-- =========================================================
-- CREATE PRESCRIPTION
-- =========================================================

QBCore.Functions.CreateCallback(
    "fmjf_prescription_sv:createPrescription",
    function(source, cb, data)

        local Player = QBCore.Functions.GetPlayer(source)

        if not Player then
            cb(false)
            return
        end

        local prescriptionPads =
            exports.ox_inventory:Search(
                source,
                'count',
                'prescriptionpad'
            )

        if not prescriptionPads or prescriptionPads < 1 then
            notify(
                source,
                "You don't have a prescription pad",
                'error'
            )

            cb(false)
            return
        end

        if not hasJobPerms(Player.PlayerData.job) then
            notify(
                source,
                "You don't have the right job to do this",
                'error'
            )

            cb(false)
            return
        end


        -- Validate form data
        for k, v in pairs(data) do

            if v == "" and k ~= "notes" then

                notify(
                    source,
                    "Missing form data",
                    'error'
                )

                cb(false)
                return
            end
        end


        -- Validate dosage
        local dosage = tonumber(data.dosage)

        if not dosage
            or dosage < 1
            or dosage > Config.maxDosage then

            notify(
                source,
                "Invalid dosage. Number must be greater than zero and less than " ..
                Config.maxDosage,
                'error'
            )

            cb(false)
            return
        end

        data.dosage = math.floor(dosage)


        -- Remove prescription pad
        local removed =
            exports.ox_inventory:RemoveItem(
                source,
                'prescriptionpad',
                1
            )

        if not removed then
            cb(false)
            return
        end


        -- Doctor information
        local docName =
            Config.namePrefix ..
            Player.PlayerData.charinfo.firstname ..
            " " ..
            Player.PlayerData.charinfo.lastname


        -- Prescription metadata
        local metadata = {
            docInfo = {
                name = docName,
                phone = Player.PlayerData.charinfo.phone
            },

            formInfo = data,

            unixTime = os.time()
        }


        -- Give prescription
        local added =
            exports.ox_inventory:AddItem(
                source,
                'prescription',
                1,
                metadata
            )


        if not added then

            -- Give prescription pad back
            exports.ox_inventory:AddItem(
                source,
                'prescriptionpad',
                1
            )

            notify(
                source,
                "You don't have enough inventory space",
                'error'
            )

            cb(false)
            return
        end

        cb(true)
    end
)


-- =========================================================
-- GET MEDICATION FROM PRESCRIPTION
-- =========================================================

RegisterNetEvent(
    "fmjf_prescription_sv:getMeds",
    function()

        local src = source

        local Player = QBCore.Functions.GetPlayer(src)

        if not Player then
            return
        end


        local prescriptions =
            exports.ox_inventory:Search(
                src,
                'slots',
                'prescription'
            )


        if not prescriptions or #prescriptions == 0 then

            notify(
                src,
                "You don't have any prescriptions",
                'error'
            )

            return
        end


        local playerName =
            Player.PlayerData.charinfo.firstname ..
            " " ..
            Player.PlayerData.charinfo.lastname


        local invalidPrescript = false
        local expiredPrescript = false


        for i = 1, #prescriptions do

            local item = prescriptions[i]
            local metadata = item.metadata


            if metadata then

                local formInfo = metadata.formInfo


                if formInfo and metadata.unixTime then


                    -- Expired prescription
                    if hasExpired(metadata.unixTime) then

                        exports.ox_inventory:RemoveItem(
                            src,
                            'prescription',
                            1,
                            metadata,
                            item.slot
                        )

                        expiredPrescript = true


                    -- Wrong patient
                    elseif formInfo.patient ~= playerName then

                        invalidPrescript = true


                    -- Valid prescription
                    else

                        local removed =
                            exports.ox_inventory:RemoveItem(
                                src,
                                'prescription',
                                1,
                                metadata,
                                item.slot
                            )


                        if removed then

                            local added =
                                exports.ox_inventory:AddItem(
                                    src,
                                    formInfo.medication,
                                    1,
                                    {
                                        dosage = tonumber(formInfo.dosage)
                                    }
                                )


                            if not added then

                                -- Give prescription back
                                exports.ox_inventory:AddItem(
                                    src,
                                    'prescription',
                                    1,
                                    metadata
                                )

                            end
                        end
                    end
                end
            end
        end


        if invalidPrescript then

            notify(
                src,
                "One or more of these prescriptions don't have your name on it",
                'error'
            )

        end


        if expiredPrescript then

            notify(
                src,
                "Removed one or more expired prescriptions",
                'error'
            )

        end
    end
)