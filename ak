-- Anti Knockback Loadstring
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LocalPlayer = Players.LocalPlayer

if not getgenv().SchmecktAntiKnockback then
    getgenv().SchmecktAntiKnockback = {
        Active = false,
        Connection = nil,
        IsJumping = false,
        LastVelocity = Vector3.new(0, 0, 0),
        MaxHorizontalSpeed = 60,
        MaxVerticalKnockback = 50
    }
end

local AK = getgenv().SchmecktAntiKnockback

local function setupJumpTracking(character)
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    if humanoid then
        humanoid.StateChanged:Connect(function(old, new)
            if new == Enum.HumanoidStateType.Jumping then
                AK.IsJumping = true
            elseif new == Enum.HumanoidStateType.Landed or new == Enum.HumanoidStateType.Running then
                AK.IsJumping = false
            end
        end)
    end
end

local function shouldBlockState(humanoid)
    if not humanoid then return false end
    local s = humanoid:GetState()
    return s == Enum.HumanoidStateType.Physics 
        or s == Enum.HumanoidStateType.Ragdoll 
        or s == Enum.HumanoidStateType.FallingDown
end

local function cleanChar(character)
    if not character then return end
    for _, desc in pairs(character:GetDescendants()) do
        pcall(function()
            if desc:IsA("BallSocketConstraint") 
                or desc:IsA("NoCollisionConstraint") 
                or desc:IsA("HingeConstraint") then
                desc:Destroy()
            end
        end)
    end
end

function AK.Enable()
    if AK.Active then return end
    AK.Active = true
    
    local character = LocalPlayer.Character
    if character then
        setupJumpTracking(character)
    end
    
    LocalPlayer.CharacterAdded:Connect(function(char)
        if AK.Active then
            setupJumpTracking(char)
        end
    end)
    
    pcall(function()
        local pkg = ReplicatedStorage:FindFirstChild("Packages")
        if pkg then
            local net = pkg:FindFirstChild("Net")
            if net then
                local ev = net:FindFirstChild("RE/CombatService/ApplyImpulse") or net:FindFirstChild("ApplyImpulse")
                if ev and ev:IsA("RemoteEvent") then
                    ev.OnClientEvent:Connect(function()
                        if not AK.Active then return end
                        local char = LocalPlayer.Character
                        local hrp = char and char:FindFirstChild("HumanoidRootPart")
                        if hrp then
                            task.wait()
                            local vel = hrp.AssemblyLinearVelocity
                            hrp.AssemblyLinearVelocity = Vector3.new(
                                math.clamp(vel.X, -AK.MaxHorizontalSpeed, AK.MaxHorizontalSpeed),
                                math.clamp(vel.Y, -AK.MaxVerticalKnockback, AK.MaxVerticalKnockback),
                                math.clamp(vel.Z, -AK.MaxHorizontalSpeed, AK.MaxHorizontalSpeed)
                            )
                        end
                    end)
                end
            end
        end
    end)
    
    AK.Connection = RunService.Heartbeat:Connect(function()
        if not AK.Active then return end
        
        local character = LocalPlayer.Character
        if not character then return end
        
        local hrp = character:FindFirstChild("HumanoidRootPart")
        local humanoid = character:FindFirstChild("Humanoid")
        if not hrp or not humanoid then return end
        
        local state = humanoid:GetState()
        local currentVel = hrp.AssemblyLinearVelocity
        
        if state == Enum.HumanoidStateType.Jumping then
            AK.IsJumping = true
            AK.LastVelocity = currentVel
            return
        end
        
        if state == Enum.HumanoidStateType.Landed or state == Enum.HumanoidStateType.Running then
            AK.IsJumping = false
        end
        
        if getgenv().TweenPanelRunning then
            AK.LastVelocity = currentVel
            return
        end
        
        if shouldBlockState(humanoid) then
            cleanChar(character)
            hrp.AssemblyLinearVelocity = Vector3.new(
                math.clamp(currentVel.X, -AK.MaxHorizontalSpeed, AK.MaxHorizontalSpeed),
                math.clamp(currentVel.Y, -AK.MaxVerticalKnockback, AK.MaxVerticalKnockback),
                math.clamp(currentVel.Z, -AK.MaxHorizontalSpeed, AK.MaxHorizontalSpeed)
            )
            pcall(function() humanoid:ChangeState(Enum.HumanoidStateType.Running) end)
            AK.LastVelocity = hrp.AssemblyLinearVelocity
            return
        end
        
        local newVel = currentVel
        local needsChange = false
        
        local horizontalVel = Vector3.new(currentVel.X, 0, currentVel.Z)
        if horizontalVel.Magnitude > AK.MaxHorizontalSpeed then
            local dir = horizontalVel.Unit
            newVel = Vector3.new(dir.X * AK.MaxHorizontalSpeed, newVel.Y, dir.Z * AK.MaxHorizontalSpeed)
            needsChange = true
        end
        
        if not AK.IsJumping and state ~= Enum.HumanoidStateType.Freefall then
            if currentVel.Y > AK.MaxVerticalKnockback then
                newVel = Vector3.new(newVel.X, AK.MaxVerticalKnockback, newVel.Z)
                needsChange = true
            end
        end
        
        if needsChange then
            hrp.AssemblyLinearVelocity = newVel
        end
        
        AK.LastVelocity = hrp.AssemblyLinearVelocity
    end)
end

function AK.Disable()
    AK.Active = false
    if AK.Connection then 
        AK.Connection:Disconnect() 
        AK.Connection = nil 
    end
end

return AK
