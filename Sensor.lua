sim = require 'sim'

-- Define global variables
local colorCam, efficientConveyor, state, conveyorSpeed, redBlockColor, greenBlockColor
local corout, blockSpawned

function sysCall_init()
    -- Initialize handles
    colorCam = sim.getObjectHandle("/sensor")
    efficientConveyor = sim.getObjectHandle("/efficientConveyor")

    -- Initialize state and conveyor speed
    state = "Normal"
    conveyorSpeed = 0.01 -- default conveyor speed, you can change this manually

    -- Define RGB values for red and green blocks
    redBlockColor = {255/255, 0.0, 0.0}
    greenBlockColor = {0.0, 255/255, 0.0}
    lastColor = nil

    -- Initialize block spawn flag
    blockSpawned = false

    -- Initialize coroutine
    corout = coroutine.create(coroutineMain)
end

function detectBlockInCenter(color)
    local imageBuffer, resX, resY = sim.getVisionSensorCharImage(colorCam)
    local centerX, centerY = math.floor(resX / 2), math.floor(resY / 2)
    local offset = 3 * (centerY * resX + centerX)

    local r = imageBuffer:byte(offset + 1) / 255
    local g = imageBuffer:byte(offset + 2) / 255
    local b = imageBuffer:byte(offset + 3) / 255

    return math.abs(r - color[1]) < 0.1 and math.abs(g - color[2]) < 0.1 and math.abs(b - color[3]) < 0.1
end

function sysCall_sensing()
    if state == "Normal" then
        if detectBlockInCenter(redBlockColor) then
            state = "Reddetected"
            sim.setStringSignal("blockColor", "Red")
            print("Red block detected in center")
            lastColor = "Red"
            blockSpawned = false
        elseif detectBlockInCenter(greenBlockColor) then
            state = "Greendetected"
            sim.setStringSignal("blockColor", "Green")
            print("Green block detected in center")
            lastColor = "Green"
            blockSpawned = false
        end
    elseif state == "Reddetected" then
        if not detectBlockInCenter(redBlockColor) then
            state = "Normal"
            sim.setStringSignal("blockColor", "Normal")
        end
    elseif state == "Greendetected" then
        if not detectBlockInCenter(greenBlockColor) then
            state = "Normal"
            sim.setStringSignal("blockColor", "Normal")
        end
    end
end

function sysCall_actuation()
    if state == "Normal" and not blockSpawned then
        sim.writeCustomTableData(efficientConveyor, '__ctrl__', {vel = conveyorSpeed})
        coroutine.resume(corout)
    elseif state == "Reddetected" or state == "Greendetected" then
        sim.writeCustomTableData(efficientConveyor, '__ctrl__', {vel = 0})
    end
end

function sysCall_cleanup()
    -- do some clean-up here
end

function coroutineMain()
    local posHandle = sim.getObject('/object_position')
    local pos = sim.getObjectPosition(posHandle, -1)

    while true do
        local blockReleased = sim.getStringSignal("blockReleased")
        if blockReleased == "true" and not blockSpawned then
            local hndShape = sim.createPrimitiveShape(sim.primitiveshape_cuboid, {0.04, 0.08, 0.035}, 0)
            sim.setObjectPosition(hndShape, -1, pos)
            sim.setObjectOrientation(hndShape, -1, {0, 0, 0}) -- Fixed orientation
            sim.setObjectSpecialProperty(hndShape, sim.objectspecialproperty_detectable)
            sim.setObjectInt32Param(hndShape, sim.shapeintparam_static, 0)
            sim.setObjectInt32Param(hndShape, sim.shapeintparam_respondable, 1)
            
            if lastColor == "Red" then
                sim.setShapeColor(hndShape, nil, sim.colorcomponent_ambient_diffuse, redBlockColor)
            elseif lastColor == "Green" then
                sim.setShapeColor(hndShape, nil, sim.colorcomponent_ambient_diffuse, greenBlockColor)
            end
            
            sim.setObjectFloatParam(hndShape, sim.shapefloatparam_mass, 0.05)
            blockSpawned = true
            
            sim.wait(3) -- Wait for 3 seconds before allowing another spawn
            blockSpawned = false
        end
        
        sim.wait(0.1)
    end
end
