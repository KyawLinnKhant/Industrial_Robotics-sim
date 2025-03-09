sim = require 'sim'

function sysCall_init()
    -- Dobot Object Handles
    dobotHandle = sim.getObject('/Dobot')
    gripperHandle = sim.getObject('/Dobot/suctionCup_link2')

    -- Motor Handles
    motorHandles = {}
    for i = 1, 4 do
        motorHandles[i] = sim.getObject('/Dobot/motor' .. i)
    end

    -- Motion Parameters (converted to radians)
    local vel = 22
    local accel = 40
    local jerk = 80
    maxVel = {vel * math.pi / 180, vel * math.pi / 180, vel * math.pi / 180, vel * math.pi / 180}
    maxAccel = {accel * math.pi / 180, accel * math.pi / 180, accel * math.pi / 180, accel * math.pi / 180}
    maxJerk = {jerk * math.pi / 180, jerk * math.pi / 180, jerk * math.pi / 180, jerk * math.pi / 180}

    -- Positions (converted to radians)
    homePose = {0, 0, 0, 0}
    pickUpPose = {0, 60 * math.pi / 180, 60 * math.pi / 180, 0} -- Lowered position for pick-up
    liftPose = {0, 50 * math.pi / 180, 15 * math.pi / 180, 0} -- Raised position after pick-up
    
    -- Define drop positions for each color (fixed Z offsets)
    dropPosesRed = {
        {-110 * math.pi / 180, 18 * math.pi / 180, 20 * math.pi / 180, -90 * math.pi / 180},  -- Position 1
        {-110 * math.pi / 180, 38 * math.pi / 180, 20 * math.pi / 180, -90 * math.pi / 180},  -- Position 2
        {-110 * math.pi / 180, 64 * math.pi / 180, 20 * math.pi / 180, -90 * math.pi / 180},  -- Position 3
        {-110 * math.pi / 180, 44 * math.pi / 180, 30 * math.pi / 180, -90 * math.pi / 180}   -- Position 4
    }

    dropPosesGreen = {
        {110 * math.pi / 180, 18 * math.pi / 180, 20 * math.pi / 180, -90 * math.pi / 180},  -- Position 1
        {110 * math.pi / 180, 38 * math.pi / 180, 20 * math.pi / 180, -90 * math.pi / 180},  -- Position 2
        {110 * math.pi / 180, 64 * math.pi / 180, 20 * math.pi / 180, -90 * math.pi / 180},  -- Position 3
        {110 * math.pi / 180, 44 * math.pi / 180, 30 * math.pi / 180, -90 * math.pi / 180}   -- Position 4
    }

    -- Increment stacking height after every 3 blocks
    stackingHeight = 0  -- Height of each block in meters

    -- Initialize block detection signal
    sim.setStringSignal("blockColor", "Normal") -- Reset the signal at start

    -- Current position index tracking
    positionIndex = {Red = 1, Green = 1}

    -- Block Counters
    blockCounterRed = 0
    blockCounterGreen = 0
    totalBlockCounter = 0  -- Counts total blocks encountered

    -- Coroutine setup
    corout = coroutine.create(coroutineMain)
end

function sysCall_actuation()
    if coroutine.status(corout) ~= 'dead' then
        local ok, errorMsg = coroutine.resume(corout)
        if errorMsg then
            error(debug.traceback(corout, errorMsg), 2)
        end
    else
        corout = coroutine.create(coroutineMain)
    end
end

function moveToConfig(handles, maxVel, maxAccel, maxJerk, targetConf, enableGripper)
    local params = {
        joints = handles,
        targetPos = targetConf,
        maxVel = maxVel,
        maxAccel = maxAccel,
        maxJerk = maxJerk,
    }
    sim.moveToConfig(params)

    -- Gripper Activation
    if enableGripper then
        sim.writeCustomStringData(gripperHandle, 'activity', 'on')
    else
        sim.writeCustomStringData(gripperHandle, 'activity', 'off')
    end
end

function checkCollision()
    local collisionDetected = false
    for _, motorHandle in ipairs(motorHandles) do
        local state = sim.checkCollision(motorHandle, gripperHandle)
        if state == 1 then
            collisionDetected = true
            break
        end
    end
    return collisionDetected
end

function getNextDropPose(detectedColor)
    local dropPose = {}
    local layerIndex = math.floor((totalBlockCounter % 5) / 3)  -- Calculate layer based on total blocks

    if detectedColor == "Red" then
        dropPose = dropPosesRed[positionIndex.Red]
        dropPose[3] = dropPose[3] + (layerIndex * stackingHeight)  -- Adjust Z-coordinate for layer
        positionIndex.Red = positionIndex.Red + 1
        if positionIndex.Red > #dropPosesRed then
            positionIndex.Red = 1
        end
    elseif detectedColor == "Green" then
        dropPose = dropPosesGreen[positionIndex.Green]
        dropPose[3] = dropPose[3] + (layerIndex * stackingHeight)  -- Adjust Z-coordinate for layer
        positionIndex.Green = positionIndex.Green + 1
        if positionIndex.Green > #dropPosesGreen then
            positionIndex.Green = 1
        end
    else
        print("?? Error: Unknown block color detected.")
    end

    return dropPose
end

function coroutineMain()
    local lastDetectedColor = "Normal"

    while true do
        -- Waiting for a block
        moveToConfig(motorHandles, maxVel, maxAccel, maxJerk, homePose, false)
        local detectedColor = "Normal"
        
        while detectedColor == "Normal" or detectedColor == nil do
            detectedColor = sim.getStringSignal("blockColor")
            if detectedColor ~= lastDetectedColor then
                print("?? Checking for blockColor: ", detectedColor)
                lastDetectedColor = detectedColor
            end
            sim.wait(0.1)
        end

        print("? Block detected: " .. detectedColor .. ". Starting pick and place.")

        -- Update block counters
        if detectedColor == "Red" then
            blockCounterRed = blockCounterRed + 1
            print("New Red block encountered. Total Red blocks: " .. blockCounterRed)

            -- Move Conveyor C1 when count is 5, 9, 13, 17, ... (5 + multiples of 4)
            if (blockCounterRed - 5) % 4 == 0 and blockCounterRed >= 5 then
                print("?? Moving Conveyor C1 for Red blocks! Count: " .. blockCounterRed)
                sim.setStringSignal("moveConveyorC1", "true")  
            end
        elseif detectedColor == "Green" then
            blockCounterGreen = blockCounterGreen + 1
            print("New Green block encountered. Total Green blocks: " .. blockCounterGreen)

            -- Move Conveyor C2 when count is 5, 9, 13, 17, ... (5 + multiples of 4)
            if (blockCounterGreen - 5) % 4 == 0 and blockCounterGreen >= 5 then
                print("?? Moving Conveyor C2 for Green blocks! Count: " .. blockCounterGreen)
                sim.setStringSignal("moveConveyorC2", "true")  
            end
        end

        -- Pick and Place Operations
        local dropPose = getNextDropPose(detectedColor)

        if not checkCollision() then
            moveToConfig(motorHandles, maxVel, maxAccel, maxJerk, pickUpPose, true)
            moveToConfig(motorHandles, maxVel, maxAccel, maxJerk, liftPose, true)
        else
            print("?? Collision detected during pick up. Stopping operation.")
            break
        end

        if not checkCollision() then
            moveToConfig(motorHandles, maxVel, maxAccel, maxJerk, dropPose, true)
        else
            print("?? Collision detected during move to drop position. Stopping operation.")
            break
        end

        -- **Lower before dropping**
        local loweredDropPose = {dropPose[1], dropPose[2], dropPose[3] - (-10 * math.pi / 180), dropPose[4]}
        if not checkCollision() then
            moveToConfig(motorHandles, maxVel, maxAccel, maxJerk, loweredDropPose, true)
        else
            print("?? Collision detected during lowering to drop position. Stopping operation.")
            break
        end

        print("?? Releasing block...")
        sim.writeCustomStringData(gripperHandle, 'activity', 'off')
        sim.setStringSignal("blockReleased", "true")
        sim.wait(0.5)
        sim.clearStringSignal("blockReleased")
        sim.wait(1)

        print("?? Returning to home pose...")
        moveToConfig(motorHandles, maxVel, maxAccel, maxJerk, homePose, false)

        print("?? Waiting for next block...")
    end
end
