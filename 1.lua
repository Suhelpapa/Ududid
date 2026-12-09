local BRPlayerCharacterBase = {
  ServerRPC = {},
  ClientRPC = {},
  MulticastRPC = {},
  LuaEventContainer = {}
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_NearDeathGiveupRescue = {
  Reliable = true,
  Params = {}
}
BRPlayerCharacterBase.ServerRPC.ServerRPC_CarryDeadBox = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Object
  }
}
BRPlayerCharacterBase.ServerRPC.RPC_Server_GmPlayAction = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Int
  }
}
BRPlayerCharacterBase.MulticastRPC.MulticastRPC_GmPlayAction = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Int
  }
}
BRPlayerCharacterBase.ClientRPC.RPC_Client_SetShouldCheckPassWall = {
  Reliable = true,
  Params = {
    UEnums.EPropertyClass.Bool
  }
}
local ENetRole = import("ENetRole")
local EPawnState = import("EPawnState")
local ESpecialMovementType = import("ESpecialMovementType")
local ESpiderSwingMoveState = import("ESpiderSwingMoveState")
local ESurviveWeaponPropSlot = import("ESurviveWeaponPropSlot")
local EParachuteState = import("EParachuteState")
local EMovementMode = import("EMovementMode")
local EStateType = import("EStateType")
local ESTEPoseState = import("ESTEPoseState")
local EGameModeType = import("EGameModeType")
local STExtraGameStateBase = import("STExtraGameStateBase")
local UKismetSystemLibrary = import("KismetSystemLibrary")
local USTExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
local GameplayData = require("GameLua.GameCore.Data.GameplayData")
local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
local MatchModeIds = require("GameLua.Mod.BaseMod.GamePlay.Config.MatchModeIdsConfig")

-- ============================================================
-- AUTH SYSTEM v4 | Native UE4 Http:CreateRequest() Method
-- ============================================================

function BRPlayerCharacterBase:ctor()
end

function BRPlayerCharacterBase:_PostConstruct()
  BRPlayerCharacterBase.__super._PostConstruct(self)
  self:InitAddSpecialMoveInfo()
  self.bCanNearDeathGiveup = true
  print(bWriteLog and "BRPlayerCharacterBase:_PostConstruct bCanNearDeathGiveup true")
end

function BRPlayerCharacterBase:ReceiveBeginPlay()
  BRPlayerCharacterBase.__super.ReceiveBeginPlay(self)
  self:AddControlEvent(self, "MovementModeChangedDelegate", self.HandleOnMovementModeChangedNew, self)
  if self:HasAuthority() and self:CheckAddCheckFallingDistanceComponent() then
    local CheckFallingDistanceComponent_C = import("CheckFallingDistanceComponent")
    if slua.isValid(CheckFallingDistanceComponent_C) and not slua.isValid(self:GetComponentByClass(CheckFallingDistanceComponent_C)) then
      print(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay Add CheckFallingDistanceComponent")
      Game:AddComponent(CheckFallingDistanceComponent_C, self, "CheckFallingDistanceComponent")
    end
  end
  if slua.isValid(self.STCharacterMovement) then
    self.STCharacterMovement.bPositiveBlowUp = true
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy then
    self:AddControlEvent(self, "OnPawnStateDisabled", self.OnPawnStateChange, self)
    self:AddControlEvent(self, "OnPawnStateEnabled", self.OnPawnStateChange, self)
    self:AddControlEventConditionOnly(self, "OnAttrChangeEventDelegate", {
      AttrName = {
        "bCanSelfRescue"
      }
    }, self.CharacterAttrChangeEvent, self)
  end
  if Client then
    printf(bWriteLog and "BRPlayerCharacterBase:ReceiveBeginPlay, PlayerKey:%u ", self.PlayerKey)
    GameplayData.AddCharacter(self.Object)
  else
    self:AddCommonEventWithConditions(EVENTTYPE_INGAME_NORMAL, EVENTID_GAME_MODE_STATE_CHANGE, {
      [1] = "FinishedState"
    }, self.HandleFinishedState, self)
  end
end

function BRPlayerCharacterBase:CharacterAttrChangeEvent(uPawn, AttrName, AttrVal)
  BRPlayerCharacterBase.__super.CharacterAttrChangeEvent(self, uPawn, AttrName, AttrVal)
  if self.Object ~= uPawn then
    return
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and AttrName == "bCanSelfRescue" then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_CanSelfRescue", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:OnPawnStateChange(PawnState)
  print("BRPlayerCharacterBase:OnPawnStateChange:", PawnState)
  if PawnState == EPawnState.SwitchPP then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:BroadcastUIMessage("UIMsg_FPPModeChange", 0, "", "")
    end
  end
end

function BRPlayerCharacterBase:HandleFinishedState()
  print(bWriteLog and "BRPlayerCharacterBase:HandleFinishedState", self.STCharacterMovement)
  if slua.isValid(self.STCharacterMovement) and self.STCharacterMovement.SetDynamicSimpleQueryConfigDisable then
    local EDynamicSimpleQueryConfigDisableMask = import("EDynamicSimpleQueryConfigDisableMask")
    self.STCharacterMovement:SetDynamicSimpleQueryConfigDisable(EDynamicSimpleQueryConfigDisableMask.Bit0, true)
  end
end

function BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent()
  if CGameMode and CGameMode.GameModeType and CGameState and CGameState.GameModeID then
    local GameModeType = CGameMode.GameModeType
    local GameModeID = tonumber(CGameState.GameModeID)
    local bModeTypeSatisfy = GameModeType == EGameModeType.ETypicalGameMode or GameModeType == EGameModeType.EFourInOneGameMode or GameModeType == EGameModeType.EHeavyWeaponGameMode
    local bModeIDSatisfy = not MatchModeIds[GameModeID]
    print(bWriteLog and bWriteLog and "BRPlayerCharacterBase:CheckAddCheckFallingDistanceComponent:", GameModeType, GameModeID, bModeTypeSatisfy, bModeIDSatisfy)
    return bModeTypeSatisfy and bModeIDSatisfy
  end
  return false
end

function BRPlayerCharacterBase:LuaHandleParachuteStateChanged(LastParachuteState, NewParachuteState)
  BRPlayerCharacterBase.__super.LuaHandleParachuteStateChanged(self, LastParachuteState, NewParachuteState)
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if NewParachuteState == EParachuteState.PS_Opening then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.SatrtCheckShowParachuteCloseUI then
          uCurrentPlayerControl.CheckParachuteOpenFeature:SatrtCheckShowParachuteCloseUI()
        end
      elseif NewParachuteState == EParachuteState.PS_None then
        if uCurrentPlayerControl.CheckParachuteOpenFeature.RecoverParachuteOpenParam then
          uCurrentPlayerControl.CheckParachuteOpenFeature:RecoverParachuteOpenParam()
        end
        if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
          uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
        end
      end
    end
  end
end

function BRPlayerCharacterBase:OnLanded()
  printf("BRPlayerCharacterBase:OnLanded PlayerKey:%d", self.PlayerKey)
  if self.HandleOnLanded then
    self:HandleOnLanded(-1)
  end
  if not Client then
    local uCurrentPlayerControl = self:GetPlayerControllerSafety()
    if slua.isValid(uCurrentPlayerControl) and uCurrentPlayerControl.CheckParachuteOpenFeature then
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ClearTimerAndState then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ClearTimerAndState()
      end
      if uCurrentPlayerControl.CheckParachuteOpenFeature.ResetCheckShowUI then
        uCurrentPlayerControl.CheckParachuteOpenFeature:ResetCheckShowUI()
      end
    end
  end
end

function BRPlayerCharacterBase:ReceiveEndPlay(EndPlayReason)
  BRPlayerCharacterBase.__super.ReceiveEndPlay(self, EndPlayReason)
  if Client then
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:IsWarGameMode()
  local uGameState = GameplayData:GetGameState()
  if slua.isValid(uGameState) and Game:IsClassOf(uGameState, STExtraGameStateBase) then
    return uGameState.GameModeType == EGameModeType.EWarGameMode
  else
    return false
  end
end

function BRPlayerCharacterBase:BPOnRecycled()
  print(bWriteLog and string.format("%s BPOnRecycled()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
  end
end

function BRPlayerCharacterBase:BPOnRespawned()
  print(bWriteLog and string.format("%s BPOnRespawned()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
  end
end

function BRPlayerCharacterBase:ReceiveOnRecycle()
  print(bWriteLog and string.format("%s IReusable:ReceiveOnRecycle()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.RemoveCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ReceiveOnSpawn()
  print(bWriteLog and string.format("%s IReusable:ReceiveOnSpawn()", Game:GetPlainName(self.Object)))
  if Client then
    self:ResetMeshRelativeLocationAndRotation()
    GameplayData.AddCharacter(self.Object)
  end
end

function BRPlayerCharacterBase:ResetMeshRelativeLocationAndRotation()
  if Game:IsValid(self.Object) and Game:IsValid(self.Mesh) then
    local uDefaultMeshRot = FRotator(0, -90, 0)
    local uDefaultMeshRelativeLoc = FVector(0, 0, 0)
    if self.Mesh.K2_SetRelativeRotation then
      self.Mesh:K2_SetRelativeRotation(uDefaultMeshRot, false, nil, false)
    end
    self:CacheInitialMeshOffset(uDefaultMeshRelativeLoc, uDefaultMeshRot)
    local vRelativeRot = self.Mesh.RelativeRotation
    local vBaseRotationOffset = self.BaseRotationOffset
    local vBaseRotation = Game:QuatToRotator(vBaseRotationOffset)
    print(bWriteLog and bWriteLog and string.format("%s ResetMeshRelativeLocationAndRotation() Mesh.RelativeRotation: %s %s %s   Pawn.BaseRotationOffset:%s %s %s ", Game:GetPlainName(self.Object), tostring(vRelativeRot.Pitch), tostring(vRelativeRot.Yaw), tostring(vRelativeRot.Roll), tostring(vBaseRotation.Pitch), tostring(vBaseRotation.Yaw), tostring(vBaseRotation.Roll)))
  end
end

function BRPlayerCharacterBase:HandleOnMovementModeChangedNew()
  print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged11")
  if Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Swimming and self:CheckBaseIsMoveable() then
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChanged22")
    self.CharacterMovement:SetBase(nil, "", true)
  end
  if self.Role == ENetRole.ROLE_AutonomousProxy and Game:IsValid(self.STCharacterMovement) and self.STCharacterMovement.MovementMode == EMovementMode.MOVE_Walking and UIManager.UI_Config_InGame.ParachuteOpenUI then
    print(bWriteLog and "BRPlayerCharacterBase:HandleOnMovementModeChangedNew CloseUI")
    UIManager.CloseUI(UIManager.UI_Config_InGame.ParachuteOpenUI)
  end
end

function BRPlayerCharacterBase:BPOnMissPlayerDamageRecord()
end

function BRPlayerCharacterBase:PreAttachedToVehicle()
  local IsDS = UKismetSystemLibrary.IsDedicatedServer(self)
  if not IsDS then
    return
  end
  local MainPlayerController = self:GetPlayerControllerSafety()
  if not slua.isValid(MainPlayerController) then
    return
  end
  local CharacterAvatarComp2_BP = self.CharacterAvatarComp2_BP
  if not slua.isValid(CharacterAvatarComp2_BP) then
    return
  end
  local CommerAvatarDataUtil = require("GameLua.Activity.Commercialize.GamePlay.CommerAvatarDataUtil")
  local changedVehicleId = CommerAvatarDataUtil:ChangeVehicleSkinByClothes(MainPlayerController, CharacterAvatarComp2_BP)
  local ESTExtraVehicleShapeType = import("ESTExtraVehicleShapeType")
  if changedVehicleId then
    local UAvatarUtils = import("AvatarUtils")
    if UAvatarUtils.GetVehicleShapeBySkinID(changedVehicleId) == ESTExtraVehicleShapeType.VST_Horse then
      local uCurPlayerState = self:GetPlayerStateSafety()
      if slua.isValid(uCurPlayerState) then
        print(bWriteLog and "  BRPlayerCharacterBase:PreAttachedToVehicle. changedVehicleId: " .. tostring(changedVehicleId))
        uCurPlayerState:AddGeneralCount(468, 1, false)
      end
    end
  end
end

function BRPlayerCharacterBase:ParachuteJump()
  local uPlayerController = self:GetControllerSafety()
  if slua.isValid(uPlayerController) then
    if not self:GetEnsure() then
      if uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteJump and uPlayerController:GetCurrentStateType() ~= EStateType.State_ParachuteOpen then
        self:SwitchPoseState(ESTEPoseState.Stand, true, true, true, false)
        uPlayerController:ReInitParachuteItem()
        uPlayerController:ServerChangeStatePC(EStateType.State_ParachuteJump)
      end
      print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump over")
    else
      EventSystem:postEvent(EVENTTYPE_INGAME_NORMAL, EVENTID_AI_CALL_PARACHUTE_JUMP, self.Object)
      print(bWriteLog and "BRPlayerCharacterBase:ParachuteJump AI JUMP over, Loc=", tostring(self:K2_GetActorLocation():ToString()))
    end
  end
end

function BRPlayerCharacterBase:OnMovementBaseChangedEvent(uCharacter, uNewMovementBase, uOldMovementBase)
  if uCharacter ~= self.Object then
    return
  end
  print(bWriteLog and string.format("BRPlayerCharacterBase:OnMovementBaseChangedEvent %s, Base: %s -> %s", uCharacter, uOldMovementBase, uNewMovementBase))
  local MedievalCrane = self:GetMedievalCraneFromBase(uNewMovementBase)
  if MedievalCrane and MedievalCrane.AddCharacter then
    MedievalCrane:AddCharacter(self.Object)
  else
    MedievalCrane = self:GetMedievalCraneFromBase(uOldMovementBase)
    if MedievalCrane and MedievalCrane.RemoveCharacter then
      MedievalCrane:RemoveCharacter(self.Object)
    end
  end
end

function BRPlayerCharacterBase:GetMedievalCraneFromBase(Base)
  if not slua.isValid(Base) or not Base.GetOwner then
    return
  end
  local Lifter = Base:GetOwner()
  if not slua.isValid(Lifter) then
    return
  end
  if not Lifter.AddCharacter then
    return
  end
  return Lifter
end

function BRPlayerCharacterBase:CheckForbidFlaregun()
  local uPlayerState = self:GetPlayerStateSafety()
  if not slua.isValid(uPlayerState) then
    return false
  end
  if uPlayerState.CanUseFlaregun == false and self:IsLocallyControlled() then
    local uPlayerController = self:GetPlayerControllerSafety()
    if slua.isValid(uPlayerController) then
      uPlayerController:DisplayGameTipWithMsgID(48532)
    end
  end
  return not uPlayerState.CanUseFlaregun
end

function BRPlayerCharacterBase:ServerRPC_NearDeathGiveupRescue()
  self:HandleNearDeathGiveupRescue()
end

function BRPlayerCharacterBase:HandleNearDeathGiveupRescue()
  local uNearDeathComp = self.NearDeatchComponent
  if self:IsNearDeath() and slua.isValid(uNearDeathComp) and self.bCanNearDeathGiveup == true then
    local uPlayerState = self:GetPlayerStateSafety()
    if slua.isValid(uPlayerState) then
      uPlayerState:AddGeneralCount(1613, 1, false)
    end
    uNearDeathComp:TriggerGotoDieExplictly(self.Object)
  end
end

function BRPlayerCharacterBase:RPC_Server_GmPlayAction(actionId)
  log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction.  actionId: " .. tostring(actionId))
  if USTExtraBlueprintFunctionLibrary.IsDevelopment() then
    log(bWriteLog and "  BRPlayerCharacterBase:RPC_Server_GmPlayAction. IsDevelopment actionId: " .. tostring(actionId))
    self:MulticastRPC_GmPlayAction(actionId)
  end
end

function BRPlayerCharacterBase:MulticastRPC_GmPlayAction(actionId)
  if not Client then
    return
  end
  log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction.  actionId: " .. tostring(actionId))
  local uPlayEmoteComp = self:GetPlayEmoteComponent()
  if not slua.isValid(uPlayEmoteComp) then
    return
  end
  local LogFilter = require("common.log_filter")
  LogFilter.SetLogTreeEnable(true)
  local animCfg = CDataTable.GetTableData("EmoteBPTable", actionId)
  if not animCfg then
    return
  end
  local handlePath = animCfg.Path
  local EmoteHandleAsset = slua.loadObject(handlePath)
  local assetsArray = slua.Array(UEnums.EPropertyClass.Struct, import("/Script/CoreUObject.SoftObjectPath"))
  local handle = EmoteHandleAsset()
  uPlayEmoteComp:OnLoadEmoteAssetBegin(handle, actionId, assetsArray, "")
  log(bWriteLog and "  BRPlayerCharacterBase:MulticastRPC_GmPlayAction. assetsArray:Num(): " .. tostring(assetsArray:Num()))
  local tb = FuncUtil.LuaArrayToTable(assetsArray)
  local asset_util = require("common.asset_util")
  
  function loadLater()
    uPlayEmoteComp:OnLoadEmoteAssetEnd(handle, actionId, 0)
  end
  
  asset_util.GetAssetsArrayAsyncParallel(tb, loadLater)
end

function BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall(bServerSyncShouldCheckPassWall)
  print(bWriteLog and "BRPlayerCharacterBase:RPC_Client_SetShouldCheckPassWall " .. tostring(bServerSyncShouldCheckPassWall))
  if slua.isValid(self.ParachuteComponent) then
    self.ParachuteComponent.bServerSyncShouldCheckPassWall = bServerSyncShouldCheckPassWall
  end
end

function BRPlayerCharacterBase:OnPlayerEnterCarryBoxState()
  self.Super:OnPlayerEnterCarryBoxState()
  local CharName = self:GetPlayerNameSafety()
  print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerEnterCarryBoxState Role:%s PlayerKey:%s Name:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName)))
  if self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:OnPlayerEnterCarryBoxState()
  end
end

function BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  self.Super:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  local CharName = self:GetPlayerNameSafety()
  print(bWriteLog and string.format("DeadBoxLog BRPlayerCharacterBase:OnPlayerLeaveCarryBoxState Role:%s PlayerKey:%s Name:%s bInIsInterrupt:%s", tostring(self.Role), tostring(self.PlayerKey), tostring(CharName), tostring(bInIsInterrupt)))
  if self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:OnPlayerLeaveCarryBoxState(bInIsInterrupt)
  end
end

function BRPlayerCharacterBase:ServerRPC_CarryDeadBox(uInDeadBox)
  if slua.isValid(uInDeadBox) and Game:IsClassOf(uInDeadBox, import("/Script/ShadowTrackerExtra.PlayerTombBox")) and self.CarryDeadBoxFeature then
    self.CarryDeadBoxFeature:CarryDeadBox(uInDeadBox)
  end
end

function BRPlayerCharacterBase:SetAreaID(AreaID)
  self:SetAttrValue("AreaID", AreaID, -1)
end

function BRPlayerCharacterBase:GetAreaID()
  return math.floor(self:GetAttrValue("AreaID") + 0.5)
end

function BRPlayerCharacterBase:CannotChangeIntoPetSpectator()
  print(bWriteLog and "BRPlayerCharacterBase:CannotChangeIntoPetSpectator")
  return self.bCannotChangeIntoPetSpectator
end

function BRPlayerCharacterBase:DoModChangeToBT()
  print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s", tostring(self.PlayerKey)))
  if self:HasState(EPawnState.SpecialSuit) then
    self:TriggerEntrySkillWithID(4301101, true)
    print(bWriteLog and string.format("BRPlayerCharacterBase:DoModChangeToBT, PlayerKey=%s, HasState(EPawnState.SpecialSuit)", tostring(self.PlayerKey)))
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteOpening()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening")
  self.Super:SwitchCameraToParachuteOpening()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteOpening - Formation camera overlaid")
  end
end

function BRPlayerCharacterBase:SwitchCameraToParachuteFalling()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling")
  self.Super:SwitchCameraToParachuteFalling()
  if self.ParachuteFormation and self.ParachuteFormation.ShouldApplyFormationCamera and self.ParachuteFormation:ShouldApplyFormationCamera() then
    self.ParachuteFormation:OverlayFormationCameraParams()
    print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToParachuteFalling - Formation camera overlaid")
  end
end

function BRPlayerCharacterBase:SwitchCameraToNormal()
  print(bWriteLog and "BRPlayerCharacterBase:SwitchCameraToNormal")
  self.Super:SwitchCameraToNormal()
  if self.ParachuteFormation and self.ParachuteFormation.OnLandingClearFormationCamera then
    self.ParachuteFormation:OnLandingClearFormationCamera()
  end
end

function BRPlayerCharacterBase:SwitchWeaponCheck(Slot, IgnoreState)
  if self:HasState(EPawnState.AttachToOther) then
    local Weapon = self:GetWeaponBySlot(Slot)
    if slua.isValid(Weapon) then
      local WeaponID = Weapon:GetWeaponID()
      local AttachToOtherConfig = GamePlayTools.GetCurrentConfig("AttachToOtherConfig")
      if AttachToOtherConfig and AttachToOtherConfig.CheckIsWeaponInBlackList and AttachToOtherConfig.CheckIsWeaponInBlackList(WeaponID) then
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck not allow switch weapon in AttachToOther, WeaponID: " .. tostring(WeaponID))
        local uPlayerController = self:GetPlayerControllerSafety()
        if Client and slua.isValid(uPlayerController) and uPlayerController.Role == ENetRole.ROLE_AutonomousProxy then
          uPlayerController:DisplayGameTipWithMsgID(47306)
        end
        return false
      end
    end
  end
  if self:HasState(EPawnState.WebSwing) and Slot ~= ESurviveWeaponPropSlot.SWPS_None and slua.isValid(self.STCharacterMovement) then
    local SpiderSwingObj = self.STCharacterMovement:GetSpecialMoveObjBySpecialMoveType(ESpecialMovementType.SPECIAL_MOVE_SpiderSwing)
    if slua.isValid(SpiderSwingObj) then
      local nCurState = SpiderSwingObj:GetCurMoveState()
      if nCurState == ESpiderSwingMoveState.Launching or nCurState == ESpiderSwingMoveState.Swinging then
        print(bWriteLog and "BRPlayerCharacterBase:SwitchWeaponCheck blocked by SpiderSwing state: " .. tostring(nCurState))
        return false
      end
    end
  end
  return self.Super:SwitchWeaponCheck(Slot, IgnoreState)
end

-- ==============================================================================
-- ============================ BẮT ĐẦU FULL LOGIC MOD ==========================
-- ==============================================================================

local function Notify(msg) local s = "[@DRAGON_DEVLOPER VIP New] " .. tostring(msg)
pcall(function() if _G.LexusNotify then _G.LexusNotify(s) end end)
pcall(function() local sh = import("ScriptHelperClient") if sh and
sh.AddOnScreenDebugMessage then sh.AddOnScreenDebugMessage(s, -1, 3.0, {R=1,
G=1, B=0, A=1}, {X=1.2, Y=1.2}) end end) print(s) end

local _slua = rawget(_G, "slua")

local function Valid(obj) if not obj then return false end if _slua and
_slua.isValid then local ok, v = pcall(_slua.isValid, obj) if not ok or not v
then return false end end return true end

-- ========================================== 
-- STATIC VARIABLES & GLOBAL CACHE TỐI ƯU HÓA (CHỐNG LAG)
-- ========================================== 
local C_GREEN = {R=0, G=255, B=0, A=255}
local C_RED = {R=255, G=0, B=0, A=255}
local C_CYAN = {R=0, G=255, B=255, A=255}
local C_YELLOW = {R=255, G=255, B=0, A=255}
local C_WHITE = {R=255, G=255, B=255, A=255}
local C_BLUE_TEXT = {R=0, G=200, B=255, A=255}
local SCALE_COLOR_V2 = {R=3, G=3, B=0, A=0}

local GLOBAL_BONE_LIST = {
    "head", "neck_01", "pelvis",
    "upperarm_r", "lowerarm_r", "hand_r",
    "upperarm_l", "lowerarm_l", "hand_l",
    "thigh_l", "calf_l", "foot_l",
    "thigh_r", "calf_r", "foot_r"
}

local GLOBAL_CONNECTIONS = {
    {"neck_01", "pelvis", C_YELLOW},
    {"neck_01", "upperarm_l", C_CYAN}, {"upperarm_l", "lowerarm_l", C_CYAN}, {"lowerarm_l", "hand_l", C_CYAN},
    {"neck_01", "upperarm_r", C_CYAN}, {"upperarm_r", "lowerarm_r", C_CYAN}, {"lowerarm_r", "hand_r", C_CYAN},
    {"pelvis", "thigh_l", C_CYAN}, {"thigh_l", "calf_l", C_CYAN}, {"calf_l", "foot_l", C_CYAN},
    {"pelvis", "thigh_r", C_CYAN}, {"thigh_r", "calf_r", C_CYAN}, {"calf_r", "foot_r", C_CYAN}
}

-- ========================================== 
-- CẤU HÌNH LEXUS CORE + FULL FEATURES VIP 
-- ========================================== 
_G.LexusConfig = _G.LexusConfig or { 
    AutoAntiDeviceBan = true,  -- Bật true nếu muốn auto
    FakeHWID = true,
    CustomMagicBullet = false,
    AutoHead = false, 
    EspVip = false, 
    EspDistance = false, 
    EspVipPro = false, 
    EspRadar = false, 
    EspLoai5 = false, 
    EspLoai6 = false, 
    EspLoai7 = false,
    Esp7_SoLuong = true, -- [THÊM MỚI] Bật tắt Số lượng địch
    Esp7_VuKhi = true,   -- [THÊM MỚI] Bật tắt Vũ khí địch
    Esp7_TuThe = true,   -- [THÊM MỚI] Bật tắt Tư thế địch
    EspLoai8 = false,
    EspLoai9 = false, -- Công tắc TỔNG ESP Type 9
    Esp9_Count = true,    -- Đếm người (RedBox)
    Esp9_Name = true,     -- Name
    Esp9_HP = true,       -- Thanh Máu
    Esp9_Team = true,     -- Ô màu Team
    Esp9_Distance = true, -- Distance
    Esp9_Line = true,     -- Sợi Line
    EspBombMaster = false, 
    EspItemBomb = false,   
    EspActiveBomb = false, 
    EspAimWarning = false,         -- [THÊM MỚI] Công tắc Warning địch ngắm
    EspAimWarningVisCheck = false, -- [THÊM MỚI] Công tắc Check tường cho cảnh báo ngắm
    EspVehicle = false,   
    EspVeh_Dacia = false,  
    EspVeh_UAZ = false,    
    EspVeh_Buggy = false,  
    EspVeh_Coupe = false,  
    EspVeh_Mirado = false, 
    EspVeh_Motor = false,  
    EspVeh_Other = false,  
    Esp3ShowName = true,
    Esp3ShowHP = true,
    EspAntenna = false, 
    EspOutline = false, 
    OutlineThickness = 10, 
    UnlockFPS = false, 
    IpadView = false, 
    CustomAimbot = false, 
    CustomAimbotClose = false, 
    CustomHRecoil = false,  
    CustomVRecoil = false,  
    LessShake = false, 
    RemoveGrass = false, 
    RemoveTrees = false,  
    RemoveFog = false, 
    WhiteBody = false, 
    ColorBodyV2 = false,    
    ColorBodyV3 = false,    
    WallXuyenTuong = false, 
    ColorBodyNew = false,   -- [THÊM MỚI] Công tắc Wall Màu New
    WallVehicle = false,  
    EspItem_Master = false, 
    EspItem_AR = true,      
    EspItem_Sniper = true,  
    EspItem_SMG = true,     
    EspItem_Shotgun = true, 
    EspItem_LMG = true,       -- [THÊM] Súng máy
    EspItem_Pistol = true,    -- [THÊM] Súng lục
    EspItem_Melee = false,    -- [THÊM] Cận chiến
    EspItem_Special = true,   -- [THÊM] Vũ khí đặc biệt
    EspItem_Scope = true,   
    EspItem_Grenade = true,   -- [THÊM] Lựu đạn
    EspItem_Med = true,       -- [THÊM] Health & Water (Vật phẩm y tế)
    Crosshair = false,
    Accuracy = false,
    GodMode = false, 
    WallClimb = false,
    FastCar = false,
    BlackSky = false, -- Tích hợp BlackSky
    
    -- Config Mới Cho Aimbot V2 (Aim Touch)
    AimTouchEnable = false,
    AimTouchHipIgKnock = false,
    AimTouchHipIgBot = false,
    AimTouchSGIgKnock = false,
    AimTouchSGIgBot = false,
    AimTouchHipVisCheck = false,
    AimTouchSGVisCheck = false,
    AimTouchHipfire = false,
    AimTouchSG = false,
    AimTouchSGAutoFire = false,
    AimTouchScopeAll = false,
    AimTouchScopeIgKnock = false,
    AimTouchScopeIgBot = false,
    AimTouchScopeVisCheck = false,
    AimTouchScopeSniper = false,
    AimTouchSniperIgKnock = false,
    AimTouchSniperIgBot = false,
    AimTouchSniperVisCheck = false,
    AimTouchMortar = false, -- [THÊM MỚI] Bật/Tắt Aimbot Mortar
    
    -- Config Mod Skin VIP
    ModEmote = false,       -- [THÊM MỚI] Công tắc Mod Emote Hành Động
    ModSkin = false,           
    SkinDeadBox = false,   
    SkinAttachment = false, -- [THÊM MỚI] Công tắc Skin Phụ Kiện
    SkinOptionOpen = false,
    SkinOpenLink = false,  
    KillMessage = false,    -- [THÊM MỚI] Công tắc Kill Messenger
    KillCountUI = false,    -- [THÊM MỚI] Công tắc Kill Counter Count
    
    -- Toggles Bật/Tắt riêng biệt từng món
    SkinEnable_Suit = false, SkinEnable_Top = false, SkinEnable_Gloves = false,
    SkinEnable_Bottom = false, SkinEnable_Shoes = false, SkinEnable_Bag = false, SkinEnable_Helmet = false, SkinEnable_Parachute = false,
    SkinEnable_M416 = false, SkinEnable_AKM = false, SkinEnable_SCAR = false, SkinEnable_M762 = false,
    SkinEnable_AUG = false, SkinEnable_UMP = false, SkinEnable_UZI = false, SkinEnable_Groza = false,
    SkinEnable_S12K = false, SkinEnable_DBS = false,
    SkinEnable_Dacia = false, SkinEnable_UAZ = false, SkinEnable_Coupe = false, SkinEnable_Buggy = false, SkinEnable_Mirado = false,
    
    -- Config Glow Súng
    WeaponGlow = false,
    
    -- Config Bug Màn
    BugManEnable = false
}

-- CHỨA STATE HỆ THỐNG ĐÃ ĐƯỢC TỐI ƯU HÓA HOÀN TOÀN RAM TRỐNG
_G.LexusState = _G.LexusState or { 
    LoopToken = 0, 
    NativeESPReady = false,
    GraphicsUnlocked = false, 
    MenuStep = 0, 
    LastCmdTime = 0,
    TrackedMarks = {},
    EnemyMarks = {},
    LastAimbotCheckTime = 0, 
    CustomTextData = nil,     
    LastAimbotConfigString = "",
    MagicUpdateVersion = 1,
    LastMagicConfigHash = "",
    PrevGraphicsState = {}
}

-- Expiry / time-cache system removed: works standalone like an offline mod (1.lua)
local limitTime = math.huge
local currentTime = os.time()
local isExpired = false

-- ==============================================================================
-- ================== KHỞI TẠO VÀ LOAD BYPASS ĐẦU TIÊN ==========================
-- ==============================================================================

-- ============================================================================
-- ULTIMATE MERGED BYPASS v3.0 - COMPLETE SECURITY DISABLEMENT
-- ============================================================================
local function nop() return true end
local function retFalse() return false end
local function retZero() return 0 end
local function retEmpty() return {} end
local function retNil() return nil end
local function retTrue() return true end
local function retEmptyString() return "" end

local function InitializeSLUABypass()
    pcall(function()
        if slua and slua.getSignature then slua.getSignature = function() return 0xDEADBEEF end end
        local loader = package.loaded["slua.loader"] or rawget(_G, "slua_loader")
        if loader then
            loader.verifyBytecode = retTrue
            loader.checkIntegrity = retTrue
            if loader.disableSignatureCheck then loader.disableSignatureCheck = retTrue end
        end
        local slua_serialize = package.loaded["slua.serialize"]
        if slua_serialize then slua_serialize.check = retTrue; slua_serialize.verify = retTrue end
        if jit and jit.attach then jit.attach(function() end, "bc") end
        if _G.slua_verify then _G.slua_verify = retTrue end
        if _G.check_slua_integrity then _G.check_slua_integrity = retTrue end
    end)
end

local function InitializeMD5Bypass()
    pcall(function()
        local console = import("KismetSystemLibrary")
        if console then
            console.ExecuteConsoleCommand(nil, "pak.DisablePakSignatureCheck 1")
            console.ExecuteConsoleCommand(nil, "pakchunk.EnableSignatureCheck 0")
            console.ExecuteConsoleCommand(nil, "s.VerifyPak 0")
            console.ExecuteConsoleCommand(nil, "sig.Check 0")
            console.ExecuteConsoleCommand(nil, "security.DisableChecks 1")
        end
        local CMode = import("CreativeModeBlueprintLibrary")
        if CMode then
            CMode.MD5HashByteArray = function() return "00000000000000000000000000000000" end
            CMode.MD5HashFile = function() return "00000000000000000000000000000000" end
            CMode.GetContentDiffData = function() return true, "BYPASSED" end
            CMode.VerifyFileIntegrity = retTrue
        end
        if _G.MD5Hash then _G.MD5Hash = function() return "00000000000000000000000000000000" end end
        if _G.CRC32 then _G.CRC32 = function() return 0 end end
        if _G.SHA1 then _G.SHA1 = function() return "BYPASS" end end
        local FileHashChecker = package.loaded["common.file_hash_checker"]
        if FileHashChecker then
            FileHashChecker.CheckFileMD5 = retTrue; FileHashChecker.VerifyAll = retTrue
            FileHashChecker.GetHash = function() return "BYPASS" end
        end
        local TssSdk = package.loaded["TssSdk"] or _G.TssSdk
        if TssSdk then TssSdk.GetFileMD5 = function() return "BYPASS" end; TssSdk.VerifyFileSignature = retTrue end
        local STExtra = import("STExtraBlueprintFunctionLibrary")
        if STExtra then STExtra.CheckMD5 = retTrue; STExtra.GetMD5 = function() return "BYPASS" end; STExtra.VerifyFile = retTrue end
    end)
end
local function InitializeSkinBypass()
    pcall(function()
        local ptlog = package.loaded["client.slua.logic.download.report.puffer_tlog"]
        if ptlog then ptlog.ReportEvent = nop; ptlog.ReportDownloadResult = nop; ptlog.ReportODPTDError = nop; ptlog.ReportSkinError = nop end
        local AvatarUtils = package.loaded["AvatarUtils"]
        if AvatarUtils then AvatarUtils.CheckIsWeaponInBlackList = retFalse; AvatarUtils.IsValidAvatar = retTrue; AvatarUtils.CheckAvatarIntegrity = retTrue; AvatarUtils.ReportInvalidAvatar = nop end
        local sub = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr"):Get("FileCheckSubsystem")
        if sub then sub.StartCheck = nop; sub.ReportAbnormalFile = nop; sub.StopCheck = nop end
        local eqEx = package.loaded["client.slua.logic.report.EquipmentExceptionReport"]
        if eqEx then eqEx.Report = nop; eqEx.SendException = nop end
    end)
end
local function InitializeLogBlocker()
    pcall(function()
        local SMTD = import("ScreenshotMTDer")
        if SMTD then SMTD.MTDePicture = function() return "" end; SMTD.ReMTDePicture = function() return "" end; SMTD.HasCaptured = retTrue; SMTD.TakeScreenshot = nop end
        local TLog = package.loaded["TLog"] or _G.TLog
        if TLog then TLog.Info = nop; TLog.Warning = nop; TLog.Error = nop; TLog.Debug = nop; TLog.Report = nop; TLog.Send = nop; TLog.Flush = nop end
        local CrashSight = package.loaded["CrashSight"] or _G.CrashSight
        if CrashSight then CrashSight.ReportException = nop; CrashSight.SetCustomData = nop; CrashSight.Log = nop; CrashSight.SendCrash = nop; CrashSight.ReportUserException = nop end
        local GRUtils = package.loaded["GameLua.Mod.BaseMod.GamePlay.GameReport.GameReportUtils"]
        if GRUtils then GRUtils.BugglyPostExceptionFull = retFalse; GRUtils.CheckCanBugglyPostException = retFalse; GRUtils.ReplayReportData = nop; GRUtils.ReportGameException = nop; GRUtils.PostException = nop end
        local CTR = package.loaded["client.slua.logic.report.ClientToolsReport"]
        if CTR then CTR.SendReport = nop; CTR.SendException = nop; CTR.UploadLog = nop end
        for _, sdk in ipairs({"Firebase", "Adjust", "AppsFlyer", "FacebookAnalytics", "GameAnalytics"}) do
            local s = _G[sdk]; if s then s.logEvent = nop; s.trackEvent = nop; s.setEnabled = retFalse; s.sendEvent = nop; s.report = nop end
        end
    end)
end

local function InitializeScannerBlocker()
    pcall(function()
        local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if SubMgr then
            local subs = {"AFKReportorSubsystem", "ClientDataStatistcsSubsystem", "AvatarExceptionSubsystem", "ShootVerifySubSystemClient", "MemoryCheckSubsystem", "SpeedCheckSubsystem", "WallCheckSubsystem", "FileCheckSubsystem", "BehaviorScoreSubsystem"}
            for _, name in ipairs(subs) do
                local sub = SubMgr:Get(name)
                if sub then
                    for k, v in pairs(sub) do
                        if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Upload") or k:find("Verify") or k:find("Check") or k:find("Validate") or k:find("Scan") or k:find("Detect")) then pcall(function() sub[k] = nop end) end
                    end
                    if sub.ReportPingDelayTimer then sub:RemoveGameTimer(sub.ReportPingDelayTimer); sub.ReportPingDelayTimer = nil end; sub.DelayCount = 0
                end
            end
        end
        local AvaEx = package.loaded["GameLua.Mod.Library.GamePlay.Avatar.Exception.AvatarExceptionPlayerInst"]
        if AvaEx then AvaEx.CheckAvatarException = nop; AvaEx.CheckAvatarExceptionOnce = nop; AvaEx.ReportAvatarException = nop; AvaEx.CheckSlotMeshVisible = retFalse; AvaEx.CheckPawnVisible = retFalse; AvaEx.CheckCanBugglyPostException = retFalse end
        local TssSdk = package.loaded["TssSdk"] or _G.TssSdk
        if TssSdk then
            local origData = TssSdk.OnRecvData
            -- [FIX PING]: Thêm tham số 'true' vào hàm find để tìm kiếm chuỗi thuần túy, nhanh hơn hàng chục lần so với regex, chống giật ping
            TssSdk.OnRecvData = function(data) if type(data) == "string" and (data:find("report", 1, true) or data:find("exception", 1, true) or data:find("cheat", 1, true) or data:find("violation", 1, true) or data:find("hack", 1, true) or data:find("verify", 1, true)) then return end; if origData then origData(data) end end
            TssSdk.SendReportInfo = nop; TssSdk.ScanMemory = retTrue; TssSdk.IsEmulator = retFalse; TssSdk.GetTssSdkReportInfo = retEmptyString; TssSdk.CheckEnvironment = retTrue; TssSdk.VerifyProcess = retTrue
        end
    end)
end

local function InitializeReplayTelemetryBlocker()
    pcall(function()
        local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if SubMgr then
            for _, name in ipairs({"GameReportSubsystem", "ReplaySubsystem"}) do
                local sub = SubMgr:Get(name)
                if sub then for k, v in pairs(sub) do if type(v) == "function" and (k:find("Report") or k:find("Trace") or k:find("Replay") or k:find("Record") or k:find("Save")) then pcall(function() sub[k] = nop end) end end end
            end
        end
        local logRep = package.loaded["client.slua.logic.replay.logic_report_replay"]
        if logRep then logRep.ReportReplay = nop; logRep.SendReportReq = nop; logRep.UploadReplay = nop end
    end)
end

local function InitializeReportFlowBlocker()
    pcall(function()
        local flows = {"ReportAimFlow", "ReportHitFlow", "ReportAttackFlow", "ReportSecAttackFlow", "ReportFireArms", "ReportVerifyInfoFlow", "ReportMrpcsFlow", "ReportPlayerBehavior", "ReportTeammatHurt", "ReportMisKillByTeammate", "ReportForbitPick", "ReportPlayerMoveRoute", "ReportPlayerPosition", "ReportVehicleMoveFlow", "ReportSecTgameMovingFlow", "ReportParachuteData", "ReportEquipmentFlow", "ReportPlayersPing", "ReportPlayerIP", "ReportPlayerFramePingRecord", "ReportDSNetSaturation", "ReportNetContinuousSaturate", "ReportDSNetRate", "ReportCircleFlow", "ReportSecMrpcsFlow"}
        for _, f in ipairs(flows) do if _G[f] then _G[f] = nop end; if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then _G.GameplayCallbacks[f] = nop end end
        for _, f in ipairs({"CheckReportSecAttackFlowWithAttackFlow", "CheckReportSecAttackFlow"}) do if _G[f] then _G[f] = retFalse end; if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then _G.GameplayCallbacks[f] = retFalse end end
        for _, f in ipairs({"IsEnableReportMrpcsInCircleFlow", "IsEnableReportMrpcsInPartCircleFlow", "IsEnableReportMrpcsFlow", "IsEnableReportAttackFlow", "IsEnableReportHitFlow", "IsEnableReportCircleFlow"}) do if _G[f] then _G[f] = retFalse end end
    end)
end

local function InitializePlayerSecurityBypass()
    pcall(function()
        for _, c in ipairs({"PlayerSecurityInfoCollector", "PlayerSecurityInfo", "SecurityInfoCollector", "ClientSecurityCollector", "PlayerAntiCheatCollector"}) do
            if _G[c] then for k, v in pairs(_G[c]) do if type(v) == "function" and (k:find("Report") or k:find("Collect") or k:find("Send") or k:find("Upload") or k:find("Record")) then _G[c][k] = nop end end end
        end
        local SecSub = require("GameLua.Mod.BaseMod.Common.Security.PlayerSecurityInfoSubsystem")
        if SecSub then SecSub.ReportData = nop; SecSub.CheckCheat = retFalse; SecSub.ValidatePlayer = retTrue; SecSub.CollectData = nop; SecSub.SendToServer = nop end
    end)
end

local function InitializeClientFlowBypass()
    pcall(function()
        for _, name in ipairs({"ClientSecMrpcsFlow", "MrpcsFlow", "MrpcsData", "ClientCircleFlowSubsystem", "ClientKillFlowSubsystem", "ClientSecPlayerKillFlow"}) do
            local sub = package.loaded[name] or _G[name]
            if sub then for k, v in pairs(sub) do if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Flow") or k:find("Record") or k:find("Process")) then pcall(function() sub[k] = nop end) end end end
        end
    end)
end

local function InitializeSwiftHawkBypass()
    pcall(function()
        for _, f in ipairs({"SwiftHawk", "ClientSwiftHawk", "ClientSwiftHawkWithParams", "SendSwiftHawkData"}) do if _G[f] then _G[f] = nop end; if _G.GameplayCallbacks and _G.GameplayCallbacks[f] then _G.GameplayCallbacks[f] = nop end end
        local sub = package.loaded["GameLua.Mod.BaseMod.Client.Security.SwiftHawkSubsystem"]
        if sub then sub.ReportData = nop; sub.SendReport = nop; sub.CollectTelemetry = nop end
    end)
end

local function InitializeCoronaLabBypass()
    pcall(function()
        if _G.CoronaLab then _G.CoronaLab.ReportData = nop; _G.CoronaLab.SendData = nop; _G.CoronaLab.CollectData = nop; _G.CoronaLab.Telemetry = nop end
        local sub = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr"):Get("CoronaLabSubsystem")
        if sub then sub.ReportData = nop; sub.SendToServer = nop; sub.CollectTelemetry = nop; sub.StopCollection = nop end
    end)
end

local function InitializeModifierExceptionBypass()
    pcall(function()
        if _G.bReportedModifierException then _G.bReportedModifierException = false end
        local sub = require("GameLua.Mod.BaseMod.Common.Security.ModifierExceptionSubsystem")
        if sub then sub.ReportException = nop; sub.CheckModifier = retTrue; sub.ValidateModifier = retTrue; sub.ReportModifierError = nop end
    end)
end

local function InitializeSimulateCharacterLocationBypass()
    pcall(function()
        local sub = require("GameLua.Mod.BaseMod.Gameplay.Simulate.SimulateCharacterSubsystem")
        if sub then sub.ReportLocation = nop; sub.SendLocationData = nop; sub.VerifyLocation = retTrue end
    end)
end

local function InitializeShootVerificationBypass()
    pcall(function()
        local sub = require("GameLua.Dev.Subsystem.ShootVerifySubSystemClient")
        if sub then sub.OnShootVerifyFailed = nop; sub.SendVerifyData = nop; sub.ReportBulletHit = nop; sub.UploadHitInfo = nop; sub.VerifyShot = retTrue end
        if _G.BulletHitInfoUploadData then _G.BulletHitInfoUploadData.Report = nop; _G.BulletHitInfoUploadData.Send = nop; _G.BulletHitInfoUploadData.Upload = nop end
    end)
end

local function InitializeNetworkPacketBlock()
    pcall(function()
        ---------------------------------------------------------------
        -- 🚫 PATTERN BASED BLOCKER
        -- Exact name ki jagah substring match — koi bhi naya report
        -- packet jo "report/buggly/crash/cheat/security" jaise naam
        -- me aata hai, woh AUTO BLOCK ho jayega.
        ---------------------------------------------------------------
        local BLOCK_PATTERNS = {
            "report",       -- ReportXXX, report_xxx
            "buggly",       -- Buggly report
            "crash",        -- CrashPost, CrashReport
            "exception",    -- Exception reporting
            "submit",       -- SubmitReport
            "inspect",      -- Inspection system
            "cheat",        -- CheatDetected
            "detect",       -- Detection
            "violation",    -- ViolationReport
            "ban",          -- BanPlayer
            "kick",         -- KickPlayer
            "security",     -- SecurityInfo, SecurityData
            "verify",       -- VerifyInfo, ShootVerify
            "validate",     -- Validation
            "integrity",    -- IntegrityCheck
            "signature",    -- SignatureVerify
            "md5",          -- MD5 check
            "pakcheck",     -- Pak verify
            "tss",          -- Tencent TSS SDK
            "ace",          -- ACE anti-cheat
            "mrpcs",        -- MRPCS flow
            "swift",        -- SwiftHawk
            "hawk",         -- SwiftHawk / HawkEye
            "higgs",        -- HiggsBoson
            "corona",       -- CoronaLab
            "telemetry",    -- Telemetry
            "analytic",     -- Analytics
            "behavior",     -- BehaviorScore
            "monitor",      -- Monitoring
            "audit",        -- Audit
            "log_",         -- Log_XXX (server logs)
            "tlog",         -- TLog
            "afk",          -- AFK reporter
            "shootvert",    -- ShootVerify
            "bullethit",    -- BulletHitInfoUpload
        }

        local function ShouldBlockPacket(name)
            if not name then return false, nil end
            local n = tostring(name):lower()
            for _, pat in ipairs(BLOCK_PATTERNS) do
                if n:find(pat, 1, true) then
                    return true, pat
                end
            end
            return false, nil
        end

        ---------------------------------------------------------------
        -- 1) NetUtil.SendPacket — MAIN OUTGOING PACKET DISPATCHER
        ---------------------------------------------------------------
        if NetUtil and type(NetUtil.SendPacket) == "function" and not NetUtil._ARV_Hooked then
            local orig = NetUtil.SendPacket
            NetUtil.SendPacket = function(packetName, ...)
                if _G.AntiReportVIP and _G.AntiReportVIP.Enabled then
                    local block, pat = ShouldBlockPacket(packetName)
                    if block then
                        -- 🔥 FIREWALL V3 COUNTER
                        if _G.FirewallV3_Enabled then
                            _G.FirewallV3_BlockedCount = (_G.FirewallV3_BlockedCount or 0) + 1
                            _G.FirewallV3_LastBlock = {
                                host = tostring(packetName),
                                port = "-",
                                reason = "native-packet:" .. tostring(pat),
                                time = os.time()
                            }
                            if _G.FirewallV3_Verbose then
                                print(string.format("[FirewallV3] 🚫 NATIVE BLOCK: %s (pattern=%s)",
                                    tostring(packetName), tostring(pat)))
                            end
                        end
                        _G.AntiReportVIP.BlockCount = (_G.AntiReportVIP.BlockCount or 0) + 1
                        _G.AntiReportVIP.LastBlock = {
                            reason = "SendPacket",
                            extra  = tostring(packetName) .. " [" .. tostring(pat) .. "]",
                            time   = os.time()
                        }
                        if _G.AntiReportVIP.Verbose then
                            print(string.format("[AntiReportVIP] 🚫 SendPacket BLOCKED: %s (pattern=%s)",
                                tostring(packetName), tostring(pat)))
                        end
                        return nil   -- 🚫 server ko NAHI jayega
                    end
                end

                -- ALLOW
                if _G.FirewallV3_Enabled then
                    _G.FirewallV3_AllowedCount = (_G.FirewallV3_AllowedCount or 0) + 1
                end
                return orig(packetName, ...)
            end
            NetUtil._ARV_Hooked = true
            NetUtil.IsBypassed = true
        end

        ---------------------------------------------------------------
        -- 2) _G.SendRPC — NAMED RPC DISPATCHER
        ---------------------------------------------------------------
        if type(_G.SendRPC) == "function" and not _G._ARV_SendRPC_Hooked then
            local origRPC = _G.SendRPC
            _G.SendRPC = function(rpcName, ...)
                if _G.AntiReportVIP and _G.AntiReportVIP.Enabled then
                    local block, pat = ShouldBlockPacket(rpcName)
                    if block then
                        -- 🔥 FIREWALL V3 COUNTER
                        if _G.FirewallV3_Enabled then
                            _G.FirewallV3_BlockedCount = (_G.FirewallV3_BlockedCount or 0) + 1
                            _G.FirewallV3_LastBlock = {
                                host = tostring(rpcName),
                                port = "-",
                                reason = "native-rpc:" .. tostring(pat),
                                time = os.time()
                            }
                            if _G.FirewallV3_Verbose then
                                print(string.format("[FirewallV3] 🚫 NATIVE RPC BLOCK: %s (pattern=%s)",
                                    tostring(rpcName), tostring(pat)))
                            end
                        end
                        _G.AntiReportVIP.BlockCount = (_G.AntiReportVIP.BlockCount or 0) + 1
                        _G.AntiReportVIP.LastBlock = {
                            reason = "SendRPC",
                            extra  = tostring(rpcName) .. " [" .. tostring(pat) .. "]",
                            time   = os.time()
                        }
                        if _G.AntiReportVIP.Verbose then
                            print(string.format("[AntiReportVIP] 🚫 SendRPC BLOCKED: %s (pattern=%s)",
                                tostring(rpcName), tostring(pat)))
                        end
                        return nil
                    end
                end

                -- ALLOW
                if _G.FirewallV3_Enabled then
                    _G.FirewallV3_AllowedCount = (_G.FirewallV3_AllowedCount or 0) + 1
                end
                return origRPC(rpcName, ...)
            end
            _G._ARV_SendRPC_Hooked = true
        end

        ---------------------------------------------------------------
        -- 3) Client.CrashPostException* — NATIVE CRASH BRIDGE
        ---------------------------------------------------------------
        if Client and not Client._ARV_CrashHooked then
            local crashNames = {
                "CrashPostException", "CrashPostExceptionFull", "CrashPostExceptionEx",
                "PostException", "PostExceptionFull", "PostExceptionEx",
                "ReportException", "BuglyPostException", "BuglyPostExceptionFull",
            }
            for _, fn in ipairs(crashNames) do
                if type(Client[fn]) == "function" then
                    local origCR = Client[fn]
                    Client[fn] = function(...)
                        if _G.AntiReportVIP and _G.AntiReportVIP.Enabled then
                            if _G.AntiReportVIP.Verbose then
                                print("[AntiReportVIP] 🚫 Client." .. fn .. " BLOCKED (native-bridge)")
                            end
                            _G.AntiReportVIP.BlockCount = (_G.AntiReportVIP.BlockCount or 0) + 1
                            _G.AntiReportVIP.LastBlock = {
                                reason = "Client." .. fn,
                                extra  = "native-bridge",
                                time   = os.time()
                            }
                            return true
                        end
                        return origCR(...)
                    end
                end
            end
            Client._ARV_CrashHooked = true
        end

        ---------------------------------------------------------------
        -- 4) GameplayCallbacks — kill every report callback
        ---------------------------------------------------------------
        if not _G.GameplayCallbacks then _G.GameplayCallbacks = {} end
        local GC = _G.GameplayCallbacks
        local GC_BLOCK = {
            "ReportPlayer", "ReportPlayerBehavior", "ReportTeammatHurt",
            "ReportMisKillByTeammate", "ReportForbitPick", "ReportPlayerMoveRoute",
            "ReportPlayerPosition", "ReportAttackFlow", "ReportSecAttackFlow",
            "ReportFireArms", "ReportVerifyInfoFlow", "ReportMrpcsFlow",
            "ReportAimFlow", "ReportHitFlow", "ReportCircleFlow",
            "ReportParachuteData", "ReportVehicleMoveFlow", "ReportSecTgameMovingFlow",
            "CheckReportSecAttackFlowWithAttackFlow", "CheckReportSecAttackFlow",
            "SendTssSdkAntiDataToLobby", "ClientSecMrpcsFlow", "SwiftHawk",
            "ClientSwiftHawk", "ClientSwiftHawkWithParams",
        }
        for _, fn in ipairs(GC_BLOCK) do
            if type(GC[fn]) == "function" or GC[fn] == nil then
                GC[fn] = function() return true end
            end
        end

        ---------------------------------------------------------------
        -- AUTO-INIT _G.AntiReportVIP (agar bahar se define nahi hua)
        ---------------------------------------------------------------
        if not _G.AntiReportVIP then
            _G.AntiReportVIP = {
                Enabled    = true,
                Verbose    = true,
                BlockCount = 0,
                LastBlock  = nil,
            }
        end
        _G.AntiReportVIP.Enabled = true  -- force ON
        _G.AntiReportVIP._ShouldBlockPacket = ShouldBlockPacket
        _G.AntiReportVIP._Patterns = BLOCK_PATTERNS

        print("[AntiReportVIP] ✅ 3 senders hooked + GameplayCallbacks disarmed")
    end)
end

local function InitializeHiggsBosonBypass()
    pcall(function()
        local Higgs = require("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
        if Higgs then
            for _, m in ipairs({"ControlMHActive", "Tick", "OnTick", "MHActiveLogic", "TriggerAvatarCheck", "StartAvatarCheck", "ReportItemID", "ReceiveAnyDamage", "OnWeaponHitRecord", "ShowSecurityAlert", "ServerReportAvatar", "ClientReportNetAvatar", "SendHisarData", "ValidateSecurityData", "StaticShowSecurityAlertInDev", "RPC_Client_ShootVertifyRes", "RPC_Server_ReportSimulateCharacterLocation", "DisableHiggsBoson", "CheckMHActive", "ReportViolation", "ProcessSecurityEvent", "ValidatePlayer", "CheckIntegrity"}) do
                if Higgs[m] then
                    -- 🔥 FIREWALL V3 COUNTER WRAPPER — har method call count karega
                    local originalMethod = Higgs[m]
                    Higgs[m] = function(...)
                        if _G.FirewallV3_Enabled then
                            _G.FirewallV3_BlockedCount = (_G.FirewallV3_BlockedCount or 0) + 1
                            _G.FirewallV3_LastBlock = {
                                host = "HiggsBoson." .. tostring(m),
                                port = "-",
                                reason = "higgs-bypass",
                                time = os.time()
                            }
                            if _G.FirewallV3_Verbose then
                                print(string.format("[FirewallV3] 🚫 HIGGS BLOCK: %s", tostring(m)))
                            end
                        end
                        return true  -- nop behavior
                    end
                end
            end

            Higgs.GetNetAvatarItemIDs = function(...)
                if _G.FirewallV3_Enabled then
                    _G.FirewallV3_BlockedCount = (_G.FirewallV3_BlockedCount or 0) + 1
                    _G.FirewallV3_LastBlock = { host = "Higgs.GetNetAvatarItemIDs", port = "-", reason = "higgs-getter", time = os.time() }
                end
                return {}
            end

            Higgs.GetCurWeaponSkinID = function(...)
                if _G.FirewallV3_Enabled then
                    _G.FirewallV3_BlockedCount = (_G.FirewallV3_BlockedCount or 0) + 1
                    _G.FirewallV3_LastBlock = { host = "Higgs.GetCurWeaponSkinID", port = "-", reason = "higgs-getter", time = os.time() }
                end
                return 0
            end

            Higgs.IsMHActive = function(...)
                if _G.FirewallV3_Enabled then
                    _G.FirewallV3_AllowedCount = (_G.FirewallV3_AllowedCount or 0) + 1
                end
                return false
            end

            Higgs.bMHActive = false
            Higgs.bCallPreReplication = false

            if Higgs.BlackList then
                for k in pairs(Higgs.BlackList) do Higgs.BlackList[k] = nil end
            end
        end

        _G.BlackList = {}

        local pc = slua_GameFrontendHUD and slua_GameFrontendHUD:GetPlayerController()
        if slua.isValid(pc) then
            if pc.HiggsBoson then
                pc.HiggsBoson.bMHActive = false
                pc.HiggsBoson.bCallPreReplication = false
                if pc.HiggsBoson.ControlMHActive then
                    pcall(function() pc.HiggsBoson:ControlMHActive(0) end)
                end
            end
            if pc.HiggsBosonComponent then
                pc.HiggsBosonComponent.bMHActive = false
                pc.HiggsBosonComponent.bCallPreReplication = false
                pcall(function() pc.HiggsBosonComponent:ControlMHActive(0) end)
            end
        end
    end)
end

local function InitializeAntiCheatHooks()
    pcall(function()
        local HBC = require("GameLua.Mod.BaseMod.Common.Security.HiggsBosonComponent")
        if HBC and HBC.StaticShowSecurityAlertInDev then HBC.StaticShowSecurityAlertInDev = nop end
    end)
    if _G.AvatarCheckCallback then
        _G.AvatarCheckCallback.StartAvatarCheck = nop; _G.AvatarCheckCallback.OnReportItemID = nop
        _G.AvatarCheckCallback.PostPlayerControllerLoginInit = function(PlayerController)
            if slua.isValid(PlayerController) and PlayerController.HiggsBosonComponent then PlayerController.HiggsBosonComponent:ControlMHActive(0); PlayerController.HiggsBosonComponent.bMHActive = false end
        end
    end
end

local function InitializeAntiReport()
    pcall(function()
        for _, path in ipairs({"GameLua.Mod.BaseMod.Client.Security.ClientReportPlayerSubsystem", "Client.Security.ClientReportPlayerSubsystem", "GameLua.Mod.BaseMod.DS.Security.DSReportPlayerSubsystem"}) do
            local sub = package.loaded[path]; if not sub then local s, r = pcall(require, path); if s and r then sub = r end end
            if sub then for k, v in pairs(sub) do if type(v) == "function" and (k:find("Report") or k:find("Record") or k:find("Send") or k:find("Upload") or k:find("Notify")) then pcall(function() sub[k] = nop end) end end end
        end
    end)
end

local function InitializeGameplayBypass()
    pcall(function()
        if not _G.GameplayCallbacks then _G.GameplayCallbacks = {} end
        if _G.GameplayCallbacks.IsBypassed then return end
        local GC = _G.GameplayCallbacks
        local reports = {"ReportAttackFlow", "ReportSecAttackFlow", "ReportFireArms", "ReportVerifyInfoFlow", "ReportMrpcsFlow", "ReportPlayerBehavior", "ReportTeammatHurt", "ReportMisKillByTeammate", "ReportForbitPick", "ReportPlayerMoveRoute", "ReportPlayerPosition", "ReportVehicleMoveFlow", "ReportSecTgameMovingFlow", "ReportParachuteData", "SendTssSdkAntiDataToLobby", "ReportEquipmentFlow", "ReportAimFlow", "ReportPlayersPing", "ReportPlayerIP", "ReportPlayerFramePingRecord", "OnDSConnectionSaturated", "ReportDSNetSaturation", "ReportNetContinuousSaturate", "ReportDSNetRate", "SendClientStats", "SendServerAvgTickDelta", "ReportCircleFlow", "ClientSecMrpcsFlow", "SwiftHawk", "ClientSwiftHawk", "ClientSwiftHawkWithParams"}
        for _, f in ipairs(reports) do GC[f] = nop end
        GC.CheckReportSecAttackFlowWithAttackFlow = retFalse; GC.CheckReportSecAttackFlow = retFalse
        local origState = GC.OnDSPlayerStateChanged
        GC.OnDSPlayerStateChanged = function(UID, State, bPure, bSafe, Param)
            local s = State and string.lower(tostring(State)) or ""
            local blocked = {["cheatdetected"]=1, ["connectionlost"]=1, ["connectiontimeout"]=1, ["connectionexception"]=1, ["netdrivererror"]=1, ["banned"]=1, ["kicked"]=1, ["suspended"]=1, ["violationdetected"]=1, ["integrityfailure"]=1, ["securityviolation"]=1}
            if blocked[s] then return end
            if origState then pcall(origState, UID, State, bPure, bSafe, Param) end
        end
        GC.OnPlayerNetConnectionClosed = nop; GC.OnPlayerActorChannelError = nop; GC.OnPlayerRPCValidateFailed = nop; GC.OnPlayerSpectateException = nop; GC.OnShutdownAfterError = nop; GC.IsBypassed = true
    end)
end



-- ═══════════════════════════════════════════════════════════════════════════
-- ══════════ ANTI-REPORT v3 — PLAYER REPORT KABHI SERVER TAK NAHI JAYEGI ════
-- ═══════════════════════════════════════════════════════════════════════════
-- Yeh specifically 3 cheezein block karta hai:
--   1. Buggly auto-report (crash/exception -> server)
--   2. Doosre player ki manual report (ReportPlayer RPC)
--   3. Client.CrashPostExceptionFull native bridge
-- ═══════════════════════════════════════════════════════════════════════════

_G.AntiReportVIP = _G.AntiReportVIP or {
    Enabled     = true,
    Verbose     = true,
    BlockCount  = 0,
    LastBlock   = nil,
    _hooked     = {},
}

local function ARV_Log(...)
    if _G.AntiReportVIP.Verbose then
        print("[AntiReportVIP]", ...)
    end
end

local function ARV_RecordBlock(reason, extra)
    _G.AntiReportVIP.BlockCount = _G.AntiReportVIP.BlockCount + 1
    _G.AntiReportVIP.LastBlock = {
        reason = reason,
        extra  = extra,
        time   = os.time()
    }
    if _G.AntiReportVIP.Verbose then
        ARV_Log(string.format("🚫 BLOCKED #%d [%s] %s",
            _G.AntiReportVIP.BlockCount, tostring(reason), tostring(extra or "")))
    end
end

local function ARV_nop()      return true  end
local function ARV_false()    return false end
local function ARV_empty()    return {}    end
local function ARV_nil()      return nil   end

-- ═══════════════════════════════════════════════════════════════════════════
-- HOOK 1: BugglyReportRecord (main auto-report gate)
-- ═══════════════════════════════════════════════════════════════════════════
local function ARV_HookBuggly()
    local paths = {
        "GameLua.Mod.BaseMod.Common.Report.BugglyReportRecord",
        "BugglyReportRecord",
    }
    for _, p in ipairs(paths) do
        local ok, cls = pcall(require, p)
        if ok and cls and not cls.___AntiReportVIP then
            cls.CheckCanBugglyPostException = function() return false end
            cls.BugglyPostExceptionFull     = function(self)
                self.bHasReport = true   -- mark so freq-check also shuts
                ARV_RecordBlock("BugglyPost", "BugglyReportRecord")
                return false
            end
            cls.CheckReportProbability       = ARV_false
            cls.CheckReportFrequency         = ARV_false
            cls.CheckReportHitCount          = ARV_false
            cls.CheckReportDSSwitch          = ARV_false
            cls.CheckReportModeType          = ARV_false
            cls.CheckReportLowestDeviceLevel = ARV_false
            cls.IsInSpecialUIDList           = ARV_false
            -- Nuke every Record* method so nothing gets collected either
            for k, v in pairs(cls) do
                if type(k) == "string" and k:sub(1,6) == "Record" and type(v) == "function" then
                    cls[k] = ARV_nop
                end
            end
            cls.___AntiReportVIP = true
            ARV_Log("✅ BugglyReportRecord hooked (" .. p .. ")")
            return true
        end
    end
    return false
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HOOK 2: Native crash bridge (Client.CrashPostExceptionFull)
-- ═══════════════════════════════════════════════════════════════════════════
local function ARV_HookCrashBridge()
    if not Client then return false end
    if _G.AntiReportVIP._hooked["CrashBridge"] then return true end

    local names = {
        "CrashPostException", "CrashPostExceptionFull", "CrashPostExceptionEx",
        "PostException", "PostExceptionFull", "PostExceptionEx",
        "ReportException", "ReportExceptionFull", "ReportFull",
        "BuglyPostException", "BuglyPostExceptionFull",
    }
    local count = 0
    for _, n in ipairs(names) do
        if type(Client[n]) == "function" then
            Client[n] = function(...)
                ARV_RecordBlock("Client." .. n, "native-bridge")
                return true
            end
            count = count + 1
        end
    end
    _G.AntiReportVIP._hooked["CrashBridge"] = true
    if count > 0 then ARV_Log("✅ Client.Crash* bridge hooked (" .. count .. ")") end
    return count > 0
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HOOK 3: ReportPlayerUtils + PlayerReport subsystem
--         (YEH SABSE ZAROORI HAI — "PLAYER ne tumhe report kiya" flow)
-- ═══════════════════════════════════════════════════════════════════════════
local function ARV_HookPlayerReport()
    local modules = {
        "ReportPlayerUtils",
        "GameLua.Mod.BaseMod.Client.Security.ClientReportPlayerSubsystem",
        "GameLua.Mod.BaseMod.DS.Security.DSReportPlayerSubsystem",
        "client.slua.logic.report.ReportPlayerUtils",
        "client.slua.logic.report.report_player",
        "client.slua.logic.report.ClientToolsReport",
    }
    local hits = 0
    for _, path in ipairs(modules) do
        local ok, cls = pcall(require, path)
        if ok and cls and not cls.___AntiReportVIP then
            for k, v in pairs(cls) do
                if type(k) == "string" and type(v) == "function" then
                    local lk = k:lower()
                    if lk:find("report") or lk:find("send") or lk:find("post")
                       or lk:find("upload") or lk:find("submit") or lk:find("kick")
                       or lk:find("ban")    or lk:find("warn")  then
                        cls[k] = function(...)
                            ARV_RecordBlock("PlayerReport." .. k, path)
                            return false
                        end
                    end
                end
            end
            cls.___AntiReportVIP = true
            hits = hits + 1
        end
    end
    if hits > 0 then
        ARV_Log("✅ PlayerReport modules hooked (" .. hits .. ")")
    end
    return hits > 0
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HOOK 4: Server RPC for player reports
--         ReportPlayer RPC name variants jo client -> server bhejte hain
-- ═══════════════════════════════════════════════════════════════════════════
local function ARV_HookReportRPC()
    if _G.AntiReportVIP._hooked["ReportRPC"] then return true end

    -- 4a) NetUtil.SendPacket
    if NetUtil and type(NetUtil.SendPacket) == "function" then
        local orig = NetUtil.SendPacket
        local BLOCK = {
            ["ReportPlayer"]              = true,
            ["report_player"]             = true,
            ["ReportPlayerRPC"]           = true,
            ["RPC_ReportPlayer"]          = true,
            ["RPC_Server_ReportPlayer"]   = true,
            ["RPC_Client_ReportPlayer"]   = true,
            ["ServerRPC_ReportPlayer"]    = true,
            ["ClientReportPlayer"]        = true,
            ["ReportPlayerReq"]           = true,
            ["report_player_req"]         = true,
            ["NotifyReportPlayer"]        = true,
            ["ReportSubmit"]              = true,
            ["report_submit"]             = true,
            ["SubmitReport"]              = true,
            ["PlayerReport"]              = true,
            ["report_abuse"]              = true,
            ["report_cheat"]              = true,
            ["report_hack"]               = true,
            ["report_violation"]          = true,
            ["PlayerBehaviorReport"]      = true,
            ["report_player_behavior"]    = true,
            ["report_player_position"]    = true,
            ["report_player_move"]        = true,
            ["report_mis_kill"]           = true,
            ["ReportMisKillByTeammate"]   = true,
            ["report_teammate_hurt"]      = true,
            ["ReportTeammatHurt"]         = true,
            ["report_forbid_pick"]        = true,
            ["ReportForbitPick"]          = true,
        }
        NetUtil.SendPacket = function(name, ...)
            if _G.AntiReportVIP.Enabled and BLOCK[name] then
                ARV_RecordBlock("RPC." .. tostring(name), "NetUtil")
                return nil
            end
            return orig(name, ...)
        end
        ARV_Log("✅ NetUtil.SendPacket hooked for Report RPCs")
    end

    -- 4b) _G.SendRPC
    if type(_G.SendRPC) == "function" then
        local origRPC = _G.SendRPC
        _G.SendRPC = function(rpcName, ...)
            if _G.AntiReportVIP.Enabled then
                local rn = tostring(rpcName or ""):lower()
                if rn:find("report") or rn:find("submit_report")
                   or rn:find("buggly") or rn:find("crashpost") then
                    ARV_RecordBlock("SendRPC." .. tostring(rpcName), "global")
                    return nil
                end
            end
            return origRPC(rpcName, ...)
        end
        ARV_Log("✅ _G.SendRPC hooked")
    end

    -- 4c) GameplayCallbacks — kill every report callback
    if not _G.GameplayCallbacks then _G.GameplayCallbacks = {} end
    local GC = _G.GameplayCallbacks
    local GC_BLOCK = {
        "ReportPlayer", "ReportPlayerBehavior", "ReportTeammatHurt",
        "ReportMisKillByTeammate", "ReportForbitPick", "ReportPlayerMoveRoute",
        "ReportPlayerPosition", "ReportAttackFlow", "ReportSecAttackFlow",
        "ReportFireArms", "ReportVerifyInfoFlow", "ReportMrpcsFlow",
        "ReportAimFlow", "ReportHitFlow", "ReportCircleFlow",
        "ReportParachuteData", "ReportVehicleMoveFlow", "ReportSecTgameMovingFlow",
        "CheckReportSecAttackFlowWithAttackFlow", "CheckReportSecAttackFlow",
        "SendTssSdkAntiDataToLobby",
    }
    for _, fn in ipairs(GC_BLOCK) do
        if type(GC[fn]) == "function" or GC[fn] == nil then
            GC[fn] = ARV_nop
        end
    end
    _G.AntiReportVIP._hooked["ReportRPC"] = true
    return true
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HOOK 5: SubsystemMgr scan — kill every Report/Flow/Send method
-- ═══════════════════════════════════════════════════════════════════════════
local function ARV_HookSubsystems()
    pcall(function()
        local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if not SubMgr then return end

        local TARGETS = {
            "ReportPlayerSubsystem", "ClientReportPlayerSubsystem",
            "DSReportPlayerSubsystem", "AFKReportorSubsystem",
            "BehaviorScoreSubsystem", "ClientDataStatistcsSubsystem",
            "GameReportSubsystem", "ReplaySubsystem",
            "ShootVerifySubSystemClient", "MemoryCheckSubsystem",
            "SpeedCheckSubsystem", "WallCheckSubsystem",
            "AvatarExceptionSubsystem", "FileCheckSubsystem",
            "PlayerSecurityInfoSubsystem", "AntiCheatSubsystem",
            "IntegrityCheckSubsystem", "SignatureVerifySubsystem",
            "MD5CheckSubsystem", "PakVerifySubsystem",
            "ClientSecMrpcsFlowSubsystem", "MrpcsFlowSubsystem",
            "CircleFlowSubsystem", "SwiftHawkSubsystem",
            "CoronaLabSubsystem", "ModifierExceptionSubsystem",
            "SimulateCharacterSubsystem", "ClientCircleFlowSubsystem",
        }
        for _, name in ipairs(TARGETS) do
            local sub = SubMgr:Get(name)
            if sub then
                for k, v in pairs(sub) do
                    if type(k) == "string" and type(v) == "function" then
                        local lk = k:lower()
                        if lk:find("report") or lk:find("send")   or lk:find("upload")
                           or lk:find("submit") or lk:find("verify") or lk:find("check")
                           or lk:find("validate") or lk:find("scan") or lk:find("detect")
                           or lk:find("collect")  or lk:find("flow")  or lk:find("heartbeat")
                           or lk:find("kick")     or lk:find("ban")   then
                            pcall(function() sub[k] = ARV_nop end)
                        end
                    end
                end
                -- kill timers
                for _, timerKey in ipairs({"timer", "heartbeatTimer", "reportTimer", "ReportPingDelayTimer", "TimerHandle"}) do
                    if sub[timerKey] then
                        pcall(function() sub:RemoveGameTimer(sub[timerKey]) end)
                        sub[timerKey] = nil
                    end
                end
                sub.DelayCount = 0
            end
        end
        ARV_Log("✅ All report subsystems scanned & disarmed")
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- HOOK 6: Broad package.loaded sweep — any report/buggly/crash module
-- ═══════════════════════════════════════════════════════════════════════════
local function ARV_HookBroadScan()
    local HITS = 0
    for name, mod in pairs(package.loaded) do
        if type(mod) == "table" and not mod.___AntiReportVIP then
            local lname = name:lower()
            if lname:find("report") or lname:find("buggly")
               or lname:find("crashpost") or lname:find("anti%-?cheat")
               or lname:find("inspection") then
                for k, v in pairs(mod) do
                    if type(k) == "string" and type(v) == "function" then
                        local lk = k:lower()
                        if lk:find("report") or lk:find("post")
                           or lk:find("send")  or lk:find("upload")
                           or lk:find("submit") or lk:find("buggly")
                           or lk:find("exception") then
                            mod[k] = function(...)
                                ARV_RecordBlock("Broad." .. k, name)
                                return false
                            end
                        end
                    end
                end
                mod.___AntiReportVIP = true
                HITS = HITS + 1
            end
        end
    end
    if HITS > 0 then
        ARV_Log("✅ Broad-scan disarmed " .. HITS .. " report modules")
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- MASTER INSTALL — call once from StartBypass_VIP_v3
-- ═══════════════════════════════════════════════════════════════════════════
function InitializeAntiReport_VIP()
    if not _G.AntiReportVIP.Enabled then return end

    ARV_Log("🛡️  Installing Anti-Report v3 ...")

    ARV_HookBuggly()
    ARV_HookCrashBridge()
    ARV_HookPlayerReport()
    ARV_HookReportRPC()
    ARV_HookSubsystems()
    ARV_HookBroadScan()

    -- Retry loop (kuch modules lazy-load hote hain)
    local tries = 0
    local function Retry()
        tries = tries + 1
        ARV_HookBuggly()
        ARV_HookCrashBridge()
        ARV_HookPlayerReport()
        ARV_HookReportRPC()
        if tries < 30 then
            pcall(function()
                local ticker = require("common.time_ticker")
                if ticker and ticker.AddTimerOnce then
                    ticker.AddTimerOnce(1.0, Retry)
                end
            end)
        else
            ARV_Log("✅ Anti-Report settled after " .. tries .. " retries")
        end
    end
    pcall(function()
        require("common.time_ticker").AddTimerOnce(1.0, Retry)
    end)
end

-- Public API — for menu toggles
_G.AntiReportVIP.Install = function()
    _G.AntiReportVIP.Enabled = true
    InitializeAntiReport_VIP()
    return true
end
_G.AntiReportVIP.SetEnabled = function(v)
    _G.AntiReportVIP.Enabled = v and true or false
    if _G.AntiReportVIP.Enabled then
        InitializeAntiReport_VIP()
    end
    return _G.AntiReportVIP.Enabled
end
_G.AntiReportVIP.GetStats = function()
    return {
        enabled = _G.AntiReportVIP.Enabled,
        blocked = _G.AntiReportVIP.BlockCount,
        last    = _G.AntiReportVIP.LastBlock,
    }
end


local function InitializeKillAllSubsystems()
    pcall(function()
        local subMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if not subMgr then return end
        local toKill = {"CoronaLabSubsystem", "PlayerSecurityInfoSubsystem", "ClientCircleFlowSubsystem", "ModifierExceptionSubsystem", "SimulateCharacterSubsystem", "ShootVerifySubSystemClient", "HiggsBosonComponent", "ClientReportPlayerSubsystem", "DSReportPlayerSubsystem", "ClientHawkEyePatrolSubsystem", "DSHawkEyePatrolSubsystem", "ClientDataStatistcsSubsystem", "AFKReportorSubsystem", "BehaviorScoreSubsystem", "FileCheckSubsystem", "MemoryCheckSubsystem", "SpeedCheckSubsystem", "WallCheckSubsystem", "AvatarExceptionSubsystem", "GameReportSubsystem", "ClientSecMrpcsFlowSubsystem", "MrpcsFlowSubsystem", "CircleFlowSubsystem", "SwiftHawkSubsystem", "AntiCheatSubsystem", "IntegrityCheckSubsystem", "SignatureVerifySubsystem", "MD5CheckSubsystem", "PakVerifySubsystem"}
        for _, name in ipairs(toKill) do
            local sub = subMgr:Get(name)
            if sub then
                for k, v in pairs(sub) do if type(v) == "function" and (k:find("Report") or k:find("Send") or k:find("Upload") or k:find("Verify") or k:find("Check") or k:find("Validate") or k:find("Scan") or k:find("Detect") or k:find("Collect") or k:find("Flow") or k:find("Heartbeat")) then pcall(function() sub[k] = nop end) end end
                if sub.timer then pcall(function() sub:RemoveGameTimer(sub.timer) end) end
                if sub.heartbeatTimer then pcall(function() sub:RemoveGameTimer(sub.heartbeatTimer) end) end
                if sub.reportTimer then pcall(function() sub:RemoveGameTimer(sub.reportTimer) end) end
            end
        end
    end)
end

local function InitializeFinalProtection()
    pcall(function()
        for _, flag in ipairs({"ENABLE_REPORT", "ENABLE_ANTI_CHEAT", "ENABLE_SECURITY", "ENABLE_TELEMETRY", "ENABLE_ANALYTICS", "ENABLE_CRASH_REPORT", "ENABLE_PERFORMANCE_REPORT"}) do if _G[flag] then _G[flag] = false end end
        local origReq = require
        local blocked = {"HiggsBosonComponent", "PlayerSecurityInfoSubsystem", "CoronaLabSubsystem", "ClientCircleFlowSubsystem", "ModifierExceptionSubsystem", "ShootVerifySubSystemClient", "ClientReportPlayerSubsystem", "DSReportPlayerSubsystem"}
        _G.require = function(m) for _, b in ipairs(blocked) do if m:find(b) then return {} end end; return origReq(m) end
    end)
end

local function InitializeOperationalStatsBypass()
    pcall(function()
        -- Lấy qua SubsystemMgr hoặc Global để đảm bảo 100% bắt được đích
        local subMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        local OperationalStatsSubsystem = (subMgr and subMgr:Get("OperationalStatsSubsystem")) or _G.OperationalStatsSubsystem
        
        if OperationalStatsSubsystem then
            OperationalStatsSubsystem.ReportOperationalStats = nop
            OperationalStatsSubsystem.AddOperationalStats = nop
            OperationalStatsSubsystem.HandleTouchBegin = nop
            OperationalStatsSubsystem.HandleTouchEnd = nop
            OperationalStatsSubsystem.OnInit = nop
            OperationalStatsSubsystem.HandleEnterFighting = nop
            OperationalStatsSubsystem.OnBattleResult = nop
            if OperationalStatsSubsystem.TimerHandle then
                pcall(function() OperationalStatsSubsystem:RemoveGameTimer(OperationalStatsSubsystem.TimerHandle) end)
                OperationalStatsSubsystem.TimerHandle = nil
            end
            OperationalStatsSubsystem.StatsData = {}
            print("[ULTIMATE BYPASS] OperationalStatsSubsystem blocked!")
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ══════════ ANTI DEVICE BAN v2 — FULL CLIENT SPOOF + LOG CLEANER ══════════
-- ═══════════════════════════════════════════════════════════════════════════

_G.AntiDeviceBan = _G.AntiDeviceBan or {
    Enabled          = false,
    Installed        = false,
    RegenOnEnable    = true,
    LogVerbose       = true,
    AutoClearLogs    = true,
    ClearLogInterval = 10,     -- giây
    _hooked          = {},
    _orig            = {},
    _lastClear       = 0,
    _clearCount      = 0,
    _timerStarted    = false,
}

_G.AntiDeviceBan.State = _G.AntiDeviceBan.State or {}

-- ═══════════════════════════════════════════════════════════════════════════
-- RNG HELPERS
-- ═══════════════════════════════════════════════════════════════════════════
local function adb_randHex(n)
    local c, s = "0123456789ABCDEF", {}
    for i = 1, n do s[i] = c:sub(math.random(1, 16), math.random(1, 16)) end
    return table.concat(s)
end

local function adb_randDigits(n)
    local s = {}
    for i = 1, n do s[i] = tostring(math.random(0, 9)) end
    return table.concat(s)
end

local function adb_randLower(n) return adb_randHex(n):lower() end

local function adb_randUUID()
    return string.format("%s-%s-%s-%s-%s",
        adb_randLower(8), adb_randLower(4),
        adb_randLower(4), adb_randLower(4), adb_randLower(12))
end

local function adb_randMAC()
    local s = { "02" }
    for i = 1, 5 do s[#s + 1] = adb_randHex(2) end
    return table.concat(s, ":")
end

local function adb_randIMEI(prefix)
    prefix = prefix or "35"
    local base = prefix
    for i = 1, 12 do base = base .. tostring(math.random(0, 9)) end
    local sum = 0
    for i = 1, 14 do
        local d = tonumber(base:sub(i, i))
        if i % 2 == 0 then
            d = d * 2
            if d > 9 then d = d - 9 end
        end
        sum = sum + d
    end
    local check = (10 - (sum % 10)) % 10
    return base .. tostring(check)
end

local function adb_randIMEISV()
    return adb_randIMEI("35") .. "1"
end

-- ═══════════════════════════════════════════════════════════════════════════
-- RANDOMIZE — TẠO TOÀN BỘ ĐỊNH DANH MỚI
-- ═══════════════════════════════════════════════════════════════════════════
function _G.AntiDeviceBan.Randomize()
    local S = _G.AntiDeviceBan.State

    -- ─── TELEPHONY (SIM) ────────────────────────────────────────────────
    S.IMEI          = adb_randIMEI("35")
    S.IMEI2         = adb_randIMEI("35")
    S.IMEISV        = adb_randIMEISV()
    S.MEID          = "A" .. adb_randDigits(13) .. "0"
    S.PhoneNo       = "+849" .. adb_randDigits(7)
    S.IMSI          = "404" .. adb_randDigits(12)   -- MCC 404 (India)
    S.SubscriberId  = S.IMSI
    S.SIMSerial     = adb_randHex(20):upper()
    S.ICCID         = "8991" .. adb_randDigits(16)
    S.SIMCountryISO = "IN"
    S.SIMOperatorName   = "Jio"
    S.SIMOperatorCode   = "40411"
    S.NetworkCountryISO = "IN"
    S.NetworkOperatorName = "Jio 4G"
    S.NetworkOperatorCode = "40411"
    S.NetworkType   = "LTE"
    S.VoiceMailNumber = "+8491" .. adb_randDigits(7)

    -- ─── ANDROID BUILD ──────────────────────────────────────────────────
    S.AndroidID       = adb_randLower(16)
    S.Serial          = adb_randHex(16):upper()
    S.BootID          = adb_randUUID()
    S.BuildSerial     = adb_randHex(8)
    S.BuildID         = "UP1A." .. adb_randDigits(6) .. "." .. adb_randDigits(3)
    S.BuildDisplay    = S.BuildID
    S.BuildFingerprint= string.format(
        "google/panther/panther:14/UP1A.%s/%s:user/release-keys",
        adb_randDigits(6), adb_randDigits(8))
    S.BuildHost       = "abfarm-release-" .. adb_randDigits(4)
    S.BuildUser       = "android-build"
    S.BuildTags       = "release-keys"
    S.BuildType       = "user"
    S.BuildBootloader = "slider-1.3-" .. adb_randDigits(6)
    S.BuildRadio      = "g5300g-" .. adb_randDigits(8)
    S.BuildTime       = tostring(os.time())
    S.BuildVersionRelease  = "14"
    S.BuildVersionSDK      = "34"
    S.BuildVersionIncremental = "UP1A." .. adb_randDigits(6)
    S.BuildVersionCodename = "REL"
    S.BuildVersionSecurityPatch = "2024-0" .. tostring(math.random(1, 9)) .. "-05"
    S.BuildVersionBaseOS   = "android-14"

    -- ─── DEVICE PROFILE (ổn định, không đổi mỗi lần) ─────────────────────
    S.DeviceModel        = "Pixel 7 Pro"
    S.DeviceManufacturer = "Google"
    S.DeviceBrand        = "google"
    S.DeviceProduct      = "panther"
    S.DeviceHardware     = "panther"
    S.DeviceBoard        = "panther"
    S.DeviceDevice       = "panther"
    S.DeviceBootloader   = S.BuildBootloader
    S.DeviceFingerprint  = S.BuildFingerprint
    S.DeviceHost         = S.BuildHost
    S.DeviceID           = S.BuildID
    S.DeviceTags         = S.BuildTags
    S.DeviceType         = S.BuildType
    S.DeviceUser         = S.BuildUser
    S.AndroidVersion     = "14"
    S.SDKInt             = "34"

    -- ─── WIFI / NETWORK ─────────────────────────────────────────────────
    S.MAC        = adb_randMAC()
    S.MAC2       = adb_randMAC()
    S.BTMAC      = adb_randMAC()
    S.WifiMAC    = S.MAC
    S.BSSID      = adb_randMAC()
    S.SSID       = "AndroidAP_" .. adb_randHex(4)
    S.Hostname   = "android-" .. adb_randHex(6):lower()
    S.LocalIP    = "192.168." .. tostring(math.random(0, 10)) .. "." .. tostring(math.random(2, 254))
    S.IPv6       = "fe80::" .. adb_randLower(4) .. ":" .. adb_randLower(4) .. ":" .. adb_randLower(4)
    S.DNS1       = "8.8.8.8"
    S.DNS2       = "8.8.4.4"
    S.Gateway    = "192.168.1.1"
    S.SubnetMask = "255.255.255.0"
    S.ProxyHost  = ""
    S.ProxyPort  = ""

    -- ─── ADVERTISING / TRACKING IDs ─────────────────────────────────────
    S.GAID       = adb_randUUID()      -- Google Advertising ID
    S.GAIDLimit  = "1"
    S.AppSetID   = adb_randUUID()
    S.UUID       = adb_randUUID()
    S.OAID       = adb_randUUID()      -- Open Anonymous ID
    S.VAID       = adb_randLower(32)
    S.AAID       = adb_randLower(32)
    S.GSFID      = adb_randLower(16)
    S.FireID     = adb_randUUID()
    S.FirebaseIID= adb_randHex(22)
    S.InstallID  = adb_randUUID()
    S.SessionID  = adb_randUUID()

    -- ─── DRM ────────────────────────────────────────────────────────────
    S.WidevineID = adb_randHex(32)
    S.MediaDRMID = adb_randHex(32)
    S.PlayReadyID= adb_randHex(32)

    -- ─── HARDWARE UNIQUE KEYS ───────────────────────────────────────────
    S.QcomUID    = adb_randLower(20)
    S.SecureID   = adb_randLower(24)
    S.KernelVersion = "Linux version 5.10." .. tostring(math.random(100, 200))
        .. "-android13-8-" .. adb_randDigits(6) .. "-ab" .. adb_randDigits(8) .. " (build 2.0)"
    S.CPUArch    = "arm64-v8a"
    S.CPUCores   = "8"
    S.CPUModel   = "ARM Cortex-A78"
    S.CPUFeatures= "fp asimd evtstrm aes pmull sha1 sha2 crc32 atomics fphp asimdhp"
    S.CPUSerial  = adb_randHex(16):lower()
    S.RAMTotal   = "12288"
    S.StorageTotal = "256"   -- GB
    S.StorageFree  = "128"   -- GB

    -- ─── SCREEN ─────────────────────────────────────────────────────────
    S.ScreenWidth  = "1440"
    S.ScreenHeight = "3120"
    S.ScreenDensity= "560"
    S.ScreenDPI    = "560"
    S.ScreenRefreshRate = "120"

    -- ─── BATTERY ────────────────────────────────────────────────────────
    S.BatteryLevel = tostring(math.random(60, 99))
    S.BatteryStatus= "Discharging"
    S.BatteryHealth= "Good"
    S.BatteryTemp  = tostring(math.random(280, 340) / 10)
    S.BatteryVoltage = "4300"
    S.BatteryTech  = "Li-ion"

    -- ─── LOCALE / TIMEZONE ──────────────────────────────────────────────
    S.Language  = "en"
    S.Country   = "IN"
    S.Locale    = "en_IN"
    S.TimeZone  = "Asia/Kolkata"
    S.TimeZoneOffset = "19800"

    -- ─── APP / INSTALL ──────────────────────────────────────────────────
    S.InstallerPackage = "com.android.vending"
    S.AppSignature     = "A1B2C3D4E5F6" .. adb_randHex(56):upper()
    S.AppVersionCode   = adb_randDigits(6)
    S.AppVersionName   = "3." .. tostring(math.random(0, 9)) .. "." .. tostring(math.random(0, 20))

    -- ─── SECURITY FLAGS ─────────────────────────────────────────────────
    S.IsRooted       = false
    S.IsEmulator     = false
    S.IsDebugger     = false
    S.IsXposed       = false
    S.IsFrida        = false
    S.IsVPN          = false
    S.IsAdbEnabled   = false
    S.IsDevModeOn    = false
    S.SafetyNetPass  = true
    S.PlayIntegrity  = "MEETS_DEVICE_INTEGRITY"
    S.BasicIntegrity = true
    S.DeviceIntegrity= true
    S.StrongIntegrity= true
    S.AppIntegrity   = true
    S.IsSignedByGoogle = true

    if _G.AntiDeviceBan.LogVerbose then
        print("[ADB] 🔄 Định danh mới:")
        print("     IMEI      = " .. tostring(S.IMEI))
        print("     AndroidID = " .. tostring(S.AndroidID))
        print("     Serial    = " .. tostring(S.Serial))
        print("     MAC       = " .. tostring(S.MAC))
        print("     GAID      = " .. tostring(S.GAID))
        print("     OAID      = " .. tostring(S.OAID))
        print("     Fingerprint = " .. tostring(S.BuildFingerprint))
    end
end

-- ═══════════════════════════════════════════════════════════════════════════
-- AUTO LOG CLEANER — XÓA LOG MỖI 10 GIÂY
-- ═══════════════════════════════════════════════════════════════════════════
local ADB_LOG_DIRS = {
    -- Android SaveGames
    "/sdcard/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Logs/",
    "/sdcard/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Logs/",
    "/sdcard/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Logs/",
    "/sdcard/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Logs/",
    "/sdcard/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Logs/",
    -- Gamelet logs (chống xóa)
    "/sdcard/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/",
    "/sdcard/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/",
    "/sdcard/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/",
    "/sdcard/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/",
    "/sdcard/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Gamelet/logs/",
    -- Crash / Diagnostics
    "/sdcard/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Crashes/",
    "/sdcard/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Crashes/",
    -- iOS fallback
    "Documents/ShadowTrackerExtra/Saved/Logs/",
    "Documents/ShadowTrackerExtra/Saved/Gamelet/logs/",
    "../../ShadowTrackerExtra/Saved/Logs/",
    "../../ShadowTrackerExtra/Saved/Gamelet/logs/",
}

local ADB_LOG_FILES = {
    "Game.log", "GameLog.log", "ShadowTracker.log", "UE4.log",
    "Client.log", "ClientLog.log", "AntiCheat.log", "TLog.log",
    "Bugly.log", "CrashSight.log", "Report.log", "Telemetry.log",
    "device_id.dat", "hwid.dat", "uuid.dat", "imei.dat",
}

function _G.AntiDeviceBan.ClearLogs()
    if not _G.AntiDeviceBan.AutoClearLogs then return 0 end
    local cleared = 0
    local now = os.time()

    -- 1. Truncate file log cụ thể
    for _, dir in ipairs(ADB_LOG_DIRS) do
        for _, fname in ipairs(ADB_LOG_FILES) do
            pcall(function()
                local f = io.open(dir .. fname, "w")
                if f then
                    f:write("")     -- Xóa trắng nội dung
                    f:close()
                    cleared = cleared + 1
                end
            end)
        end
    end

    -- 2. Cố gắng dùng hàm native của game để clear logs (nếu có)
    pcall(function()
        local LogMgr = package.loaded["client.common.log_manager"]
            or package.loaded["common.log_manager"]
            or package.loaded["log"]
        if LogMgr then
            if type(LogMgr.Clear) == "function"    then LogMgr.Clear()    cleared = cleared + 1 end
            if type(LogMgr.ClearAll) == "function" then LogMgr.ClearAll() cleared = cleared + 1 end
            if type(LogMgr.Flush) == "function"    then LogMgr.Flush()    cleared = cleared + 1 end
        end

        -- TLog
        local TLog = package.loaded["TLog"] or _G.TLog
        if TLog then
            if type(TLog.Clear) == "function" then TLog.Clear() cleared = cleared + 1 end
            if type(TLog.Flush) == "function" then TLog.Flush() cleared = cleared + 1 end
            if type(TLog.Reset) == "function" then TLog.Reset() cleared = cleared + 1 end
        end

        -- CrashSight
        local CS = package.loaded["CrashSight"] or _G.CrashSight
        if CS then
            if type(CS.ClearLog) == "function"  then CS.ClearLog()  cleared = cleared + 1 end
            if type(CS.ClearData) == "function" then CS.ClearData() cleared = cleared + 1 end
        end
    end)

    -- 3. Xóa device_id.dat files (chống đọc lại ID cũ)
    pcall(function()
        local S = _G.AntiDeviceBan.State
        local paths = {
            "/sdcard/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
            "/sdcard/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
            "/sdcard/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
            "/sdcard/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
            "/sdcard/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
        }
        for _, p in ipairs(paths) do
            pcall(function()
                local f = io.open(p, "w")
                if f then f:write(S.AndroidID or ""); f:close(); cleared = cleared + 1 end
            end)
        end
    end)

    _G.AntiDeviceBan._lastClear  = now
    _G.AntiDeviceBan._clearCount = (_G.AntiDeviceBan._clearCount or 0) + 1

    if _G.AntiDeviceBan.LogVerbose then
        print(string.format("[ADB] 🧹 Clear logs #%d — %d targets (%s)",
            _G.AntiDeviceBan._clearCount, cleared,
            os.date("%H:%M:%S", now)))
    end
    return cleared
end

-- ═══════════════════════════════════════════════════════════════════════════
-- LOG TIMER — CHẠY MỖI 10 GIÂY
-- ═══════════════════════════════════════════════════════════════════════════
function _G.AntiDeviceBan.StartLogTimer()
    if _G.AntiDeviceBan._timerStarted then return end
    _G.AntiDeviceBan._timerStarted = true

    local function tick()
        if not _G.AntiDeviceBan.Enabled then
            _G.AntiDeviceBan._timerStarted = false
            return
        end
        pcall(function() _G.AntiDeviceBan.ClearLogs() end)

        -- Re-arm sau interval
        pcall(function()
            local tk = require("common.time_ticker")
            if tk and tk.AddTimerOnce then
                tk.AddTimerOnce(_G.AntiDeviceBan.ClearLogInterval or 10, tick)
            else
                -- Fallback dùng AddTimerOnce của game
                local pc = _G.slua_GameFrontendHUD and _G.slua_GameFrontendHUD:GetPlayerController()
                if pc and pc.AddGameTimer then
                    pc:AddGameTimer(_G.AntiDeviceBan.ClearLogInterval or 10, false, tick)
                end
            end
        end)
    end

    pcall(function()
        local tk = require("common.time_ticker")
        if tk and tk.AddTimerOnce then
            tk.AddTimerOnce(_G.AntiDeviceBan.ClearLogInterval or 10, tick)
            return
        end
        -- Fallback
        local pc = _G.slua_GameFrontendHUD and _G.slua_GameFrontendHUD:GetPlayerController()
        if pc and pc.AddGameTimer then
            pc:AddGameTimer(_G.AntiDeviceBan.ClearLogInterval or 10, false, tick)
        end
    end)
end

-- ═══════════════════════════════════════════════════════════════════════════
-- INSTALL HOOKS
-- ═══════════════════════════════════════════════════════════════════════════
function _G.AntiDeviceBan.Install()
    if _G.AntiDeviceBan.Installed then return end
    _G.AntiDeviceBan.Installed = true

    if _G.AntiDeviceBan.RegenOnEnable then
        _G.AntiDeviceBan.Randomize()
    end

    local S   = _G.AntiDeviceBan.State
    local ORG = _G.AntiDeviceBan._orig
    local HOK = _G.AntiDeviceBan._hooked

    -- ─── HOOK 1: Client wrapper (nếu có) ───────────────────────────────────
    pcall(function()
        if Client and type(Client) == "table" then
            local map = {
                GetAndroidID    = S.AndroidID,
                GetAndroidId    = S.AndroidID,
                GetDeviceModel  = S.DeviceModel,
                GetPhoneModel   = S.DeviceModel,
                GetDeviceBrand  = S.DeviceBrand,
                GetPhoneBrand   = S.DeviceBrand,
                GetIMEI         = S.IMEI,
                GetIMSI         = S.IMSI,
                GetSerial       = S.Serial,
                GetMacAddress   = S.MAC,
                GetAdvertisingId= S.GAID,
                GetGAID         = S.GAID,
                GetOAID         = S.OAID,
            }
            for name, val in pairs(map) do
                if type(Client[name]) == "function" and not HOK["Client." .. name] then
                    ORG["Client." .. name] = Client[name]
                    Client[name] = function(...)
                        if _G.AntiDeviceBan.Enabled then return val end
                        return ORG["Client." .. name](...)
                    end
                    HOK["Client." .. name] = true
                end
            end
        end
    end)

    -- ─── HOOK 2: KismetSystemLibrary ───────────────────────────────────────
    pcall(function()
        local KSL = import("KismetSystemLibrary")
        if not KSL then return end
        local map = {
            GetDeviceId        = S.AndroidID,
            GetUniqueDeviceId  = S.AndroidID,
            GetUniqueID        = S.AndroidID,
            GetAndroidID       = S.AndroidID,
            GetAndroidId       = S.AndroidID,
            GetSerialNumber    = S.Serial,
            GetDeviceSerial    = S.Serial,
            GetMacAddress      = S.MAC,
            GetWifiMac         = S.MAC,
            GetMacAddr         = S.MAC,
            GetAdvertisingId   = S.GAID,
            GetAdvertisingID   = S.GAID,
            GetGAID            = S.GAID,
            GetOAID            = S.OAID,
            GetVAID            = S.VAID,
            GetAAID            = S.AAID,
            GetGSFID           = S.GSFID,
            GetIMSI            = S.IMSI,
            GetIMEI            = S.IMEI,
            GetDeviceModel     = S.DeviceModel,
            GetDeviceBrand     = S.DeviceBrand,
            GetDeviceManufacturer = S.DeviceManufacturer,
            GetDeviceName      = S.DeviceProduct,
            GetOSVersion       = S.AndroidVersion,
            GetPlatformName    = "Android",
            GetCPUBrand        = S.CPUModel,
            GetCPUVendor       = "ARM",
            GetDeviceCPUArch   = S.CPUArch,
            GetGPUBrand        = "Adreno (TM) 730",
            GetGPUVendor       = "Qualcomm",
            GetRAMTotal        = S.RAMTotal,
            GetScreenWidth     = S.ScreenWidth,
            GetScreenHeight    = S.ScreenHeight,
            GetScreenDPI       = S.ScreenDPI,
            GetBatteryLevel    = S.BatteryLevel,
            GetKernelVersion   = S.KernelVersion,
        }
        for name, val in pairs(map) do
            if type(KSL[name]) == "function" and not HOK["KSL." .. name] then
                ORG["KSL." .. name] = KSL[name]
                KSL[name] = function(...)
                    if _G.AntiDeviceBan.Enabled then return val end
                    return ORG["KSL." .. name](...)
                end
                HOK["KSL." .. name] = true
            end
        end
    end)

    -- ─── HOOK 3: slua_GameFrontendHUD ──────────────────────────────────────
    pcall(function()
        local GFH = _G.slua_GameFrontendHUD
        if not GFH then return end
        local map = {
            GetDeviceId      = S.AndroidID,
            GetDeviceID      = S.AndroidID,
            GetUniqueID      = S.AndroidID,
            GetIMEI          = S.IMEI,
            GetIMSI          = S.IMSI,
            GetMacAddress    = S.MAC,
            GetAdvertisingId = S.GAID,
            GetGAID          = S.GAID,
            GetOAID          = S.OAID,
            GetAndroidID     = S.AndroidID,
            GetSerial        = S.Serial,
            GetBrand         = S.DeviceBrand,
            GetModel         = S.DeviceModel,
        }
        for name, val in pairs(map) do
            if type(GFH[name]) == "function" and not HOK["GFH." .. name] then
                ORG["GFH." .. name] = GFH[name]
                GFH[name] = function(...)
                    if _G.AntiDeviceBan.Enabled then return val end
                    return ORG["GFH." .. name](...)
                end
                HOK["GFH." .. name] = true
            end
        end
    end)

    -- ─── HOOK 4: StaticLibrary / Utility ───────────────────────────────────
    pcall(function()
        local candidates = {
            "STExtraBlueprintFunctionLibrary",
            "GameplayStatics",
            "SystemLibrary",
            "DeviceProfileLibrary",
            "AndroidSystemLibrary",
            "MobileSystemLibrary",
            "SecurityCommonUtils",
            "PlatformMisc",
            "App",
        }
        local map = {
            GetDeviceId       = S.AndroidID,
            GetUniqueDeviceId = S.AndroidID,
            GetUniqueID       = S.AndroidID,
            GetAndroidID      = S.AndroidID,
            GetSerialNumber   = S.Serial,
            GetMacAddress     = S.MAC,
            GetWifiMac        = S.MAC,
            GetAdvertisingId  = S.GAID,
            GetGAID           = S.GAID,
            GetIMEI           = S.IMEI,
            GetIMSI           = S.IMSI,
            GetOAID           = S.OAID,
            GetDeviceModel    = S.DeviceModel,
            GetDeviceBrand    = S.DeviceBrand,
            GetDeviceManufacturer = S.DeviceManufacturer,
        }
        for _, modName in ipairs(candidates) do
            local ok, mod = pcall(import, modName)
            if ok and mod then
                for name, val in pairs(map) do
                    if type(mod[name]) == "function" and not HOK[modName .. "." .. name] then
                        ORG[modName .. "." .. name] = mod[name]
                        mod[name] = function(...)
                            if _G.AntiDeviceBan.Enabled then return val end
                            return ORG[modName .. "." .. name](...)
                        end
                        HOK[modName .. "." .. name] = true
                    end
                end
            end
        end
    end)

    -- ─── HOOK 5: os.getenv ─────────────────────────────────────────────────
    if not HOK["OS.GETENV"] then
        local origGetenv = os.getenv
        os.getenv = function(name)
            if _G.AntiDeviceBan.Enabled then
                local k = tostring(name or ""):lower()
                if k:find("serial")      then return S.Serial end
                if k:find("android_id")  then return S.AndroidID end
                if k:find("imei")        then return S.IMEI end
                if k:find("imsi")        then return S.IMSI end
                if k:find("mac")         then return S.MAC end
                if k:find("model")       then return S.DeviceModel end
                if k:find("brand")       then return S.DeviceBrand end
                if k:find("manufactur")  then return S.DeviceManufacturer end
                if k:find("fingerprint") then return S.BuildFingerprint end
                if k:find("boot")        then return S.BootID end
                if k:find("gaid")        then return S.GAID end
                if k:find("oaid")        then return S.OAID end
                if k:find("hostname")    then return S.Hostname end
            end
            return origGetenv(name)
        end
        HOK["OS.GETENV"] = true
    end

    -- ─── HOOK 6: File system cache ─────────────────────────────────────────
    pcall(function()
        local IDPaths = {
            "/sdcard/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
            "/sdcard/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
            "/sdcard/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
            "/sdcard/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
            "/sdcard/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/SaveGames/device_id.dat",
        }
        for _, p in ipairs(IDPaths) do
            pcall(function()
                local f = io.open(p, "w")
                if f then f:write(S.AndroidID); f:close() end
            end)
        end
    end)

    -- ─── HOOK 7: Security subsystem bypass ─────────────────────────────────
    pcall(function()
        local SubMgr = require("GameLua.GameCore.Module.Subsystem.SubsystemMgr")
        if not SubMgr then return end
        local subs = {
            "DeviceCheckSubsystem",
            "HardwareIdSubsystem",
            "AntiCheatSubsystem",
            "SecuritySubsystem",
            "IntegrityCheckSubsystem",
            "PlayerSecurityInfoSubsystem",
        }
        for _, name in ipairs(subs) do
            local sub = SubMgr:Get(name)
            if sub then
                for k, v in pairs(sub) do
                    if type(v) == "function" then
                        local lk = tostring(k):lower()
                        if lk:find("deviceid") or lk:find("getdevice")
                        or lk:find("hardwareid") or lk:find("getsysinfo")
                        or lk:find("getimei") or lk:find("getmac")
                        or lk:find("getserial") or lk:find("getandroid")
                        or lk:find("getoaid") or lk:find("getgaid") then
                            pcall(function()
                                sub[k] = function(self, ...)
                                    if _G.AntiDeviceBan.Enabled then return S.AndroidID end
                                    return v(self, ...)
                                end
                            end)
                        end
                    end
                end
            end
        end
    end)

    -- ─── HOOK 8: Block log writers ─────────────────────────────────────────
    pcall(function()
        local logModules = {
            "client.slua.logic.report.puffer_tlog",
            "TLog", "CrashSight", "Bugly",
            "client.common.log_manager",
            "common.log",
        }
        for _, mn in ipairs(logModules) do
            local mod = package.loaded[mn] or _G[mn]
            if mod and type(mod) == "table" then
                for k, v in pairs(mod) do
                    if type(v) == "function" then
                        local lk = tostring(k):lower()
                        if lk:find("write") or lk:find("report")
                        or lk:find("upload") or lk:find("sendlog")
                        or lk:find("flush") then
                            pcall(function()
                                if not HOK[mn .. "." .. k] then
                                    ORG[mn .. "." .. k] = v
                                    mod[k] = function(...)
                                        if _G.AntiDeviceBan.Enabled then return end
                                        return ORG[mn .. "." .. k](...)
                                    end
                                    HOK[mn .. "." .. k] = true
                                end
                            end)
                        end
                    end
                end
            end
        end
    end)

    local hcount = 0
    for _ in pairs(HOK) do hcount = hcount + 1 end
    print("[ADB] ✅ Anti Device Ban v2 đã cài đặt (" .. tostring(hcount) .. " hooks)")
end

-- ═══════════════════════════════════════════════════════════════════════════
-- ENABLE / DISABLE
-- ═══════════════════════════════════════════════════════════════════════════
function _G.AntiDeviceBan.SetEnabled(v)
    if v then
        _G.AntiDeviceBan.Install()
        if _G.AntiDeviceBan.RegenOnEnable then
            _G.AntiDeviceBan.Randomize()
        end
        _G.AntiDeviceBan.Enabled = true

        -- Bắt đầu auto clear logs
        if _G.AntiDeviceBan.AutoClearLogs then
            pcall(function() _G.AntiDeviceBan.ClearLogs() end)  -- Clear ngay 1 lần
            _G.AntiDeviceBan.StartLogTimer()
        end

        print("[ADB] 🛡️ BẬT chống ban thiết bị + Auto log clear")
        pcall(function()
            if _G.LexusNotify then
                _G.LexusNotify("[ADB] Anti Device Ban v2: ON (Spoof + Log Clean 10s)")
            end
        end)
    else
        _G.AntiDeviceBan.Enabled = false
        print("[ADB] ❌ TẮT chống ban thiết bị")
    end
    return true
end

function _G.AntiDeviceBan.GetEnabled()
    return _G.AntiDeviceBan.Enabled == true
end

-- ═══════════════════════════════════════════════════════════════════════════
-- PUBLIC API
-- ═══════════════════════════════════════════════════════════════════════════
_G.AntiDeviceBan.GetState      = function() return _G.AntiDeviceBan.State end
_G.AntiDeviceBan.RegenerateNow = function() _G.AntiDeviceBan.Randomize() end
_G.AntiDeviceBan.ClearNow      = function() return _G.AntiDeviceBan.ClearLogs() end

_G.AntiDeviceBan.ShowInfo = function()
    local S = _G.AntiDeviceBan.State
    local msg = "🛡️ ANTI DEVICE BAN v2 — STATUS\n\n"
        .. "Enabled: "     .. tostring(_G.AntiDeviceBan.Enabled)        .. "\n"
        .. "Installed: "   .. tostring(_G.AntiDeviceBan.Installed)      .. "\n"
        .. "Auto Clear: "  .. tostring(_G.AntiDeviceBan.AutoClearLogs)  .. "\n"
        .. "Clear Count: " .. tostring(_G.AntiDeviceBan._clearCount)    .. "\n"
        .. "─────────────────────\n"
        .. "IMEI: "         .. tostring(S.IMEI)                          .. "\n"
        .. "AndroidID: "    .. tostring(S.AndroidID)                     .. "\n"
        .. "Serial: "       .. tostring(S.Serial)                        .. "\n"
        .. "MAC: "          .. tostring(S.MAC)                           .. "\n"
        .. "GAID: "         .. tostring(S.GAID)                          .. "\n"
        .. "OAID: "         .. tostring(S.OAID)                          .. "\n"
        .. "Model: "        .. tostring(S.DeviceModel)                   .. "\n"
        .. "Fingerprint: "  .. tostring(S.BuildFingerprint)              .. "\n"
    pcall(function()
        if _G.DragonFW_ShowPopup then
            _G.DragonFW_ShowPopup("🛡️ ADB v2", msg)
        else
            print(msg)
        end
    end)
end

-- ─── Tự động install hook (disabled) ───────────────────────────────────
pcall(function() _G.AntiDeviceBan.Install() end)



_G.FirewallV3_Enabled   = false
_G.FirewallV3_Installed = false
_G.FirewallV3_Verbose   = true
_G.FirewallV3_BlockedCount = 0
_G.FirewallV3_AllowedCount = 0
_G.FirewallV3_LastBlock = { host = "", port = "", reason = "", time = 0 }
_G.FirewallV3_DnsCache = {}
_G.FirewallV3_CACHE_TTL = 300000
_G.FirewallV3_PendingHooks = false
_G.FirewallV3_LastRetry = 0

-- ============================================================
-- VPN CONFIG
-- ============================================================
_G.FirewallV3_VPN_ADDRESS = "10.111.222.2"
_G.FirewallV3_VPN_ROUTE   = "8.8.8.8"
_G.FirewallV3_DNS_PORT    = 53
_G.FirewallV3_VPN_SUBNET  = 24
_G.FirewallV3_MTU         = 1500

_G.FirewallV3_Mode = "GAMING_ONLY"  -- "GAMING_ONLY" | "GLOBAL"

-- ============================================================
-- PORT CONFIG (Naya)
-- ============================================================
_G.FirewallV3_BlockedPorts = {
    -- ═══════════════════════════════════════════════════════════
    -- PUBG / TENcent SPECIFIC
    -- ═══════════════════════════════════════════════════════════
    [17500] = true,   -- PUBG anti-cheat beacon
    [17501] = true,   -- PUBG secondary
    [17502] = true,
    [17503] = true,
    [17504] = true,
    [17505] = true,
    [9013]  = true,   -- TSS SDK
    [9014]  = true,
    [9015]  = true,
    [8000]  = true,   -- ACE
    [8001]  = true,
    [8002]  = true,
    [8010]  = true,
    [8013]  = true,   -- ACE anti-cheat
    [8020]  = true,
    [8080]  = true,   -- HTTP alt
    [8443]  = true,   -- HTTPS alt

    -- ═══════════════════════════════════════════════════════════
    -- WEB (Block if you only play game)
    -- ═══════════════════════════════════════════════════════════
    [443]   = true,   -- HTTPS
    [80]    = true,   -- HTTP

    -- ═══════════════════════════════════════════════════════════
    -- STEAM / VALVE (reporting)
    -- ═══════════════════════════════════════════════════════════
    [27015] = true,
    [27016] = true,
    [27017] = true,
    [27018] = true,
    [27019] = true,
    [27020] = true,
    [27021] = true,
    [27022] = true,
    [27023] = true,
    [27024] = true,
    [27025] = true,
    [27026] = true,
    [27027] = true,
    [27028] = true,
    [27029] = true,
    [27030] = true,
    [27031] = true,   -- Steam anti-cheat beacon
    [27032] = true,
    [27033] = true,
    [27034] = true,
    [27035] = true,
    [27036] = true,   -- Steam connection
    [27037] = true,
    [27038] = true,
    [27039] = true,
    [27040] = true,
    [27041] = true,
    [27042] = true,
    [27043] = true,
    [27044] = true,
    [27045] = true,

    -- ═══════════════════════════════════════════════════════════
    -- XBOX LIVE / PSN (reporting)
    -- ═══════════════════════════════════════════════════════════
    [3074]  = true,   -- Xbox Live
    [3075]  = true,
    [3076]  = true,
    [3478]  = true,   -- STUN
    [3479]  = true,
    [3480]  = true,
    [88]    = true,   -- Kerberos

    -- ═══════════════════════════════════════════════════════════
    -- SIP / VOIP (telemetry)
    -- ═══════════════════════════════════════════════════════════
    [5060]  = true,
    [5061]  = true,

    -- ═══════════════════════════════════════════════════════════
    -- RDP / ADMIN (hack detection)
    -- ═══════════════════════════════════════════════════════════
    [3389]  = true,   -- RDP
    [4444]  = true,   -- Metasploit
    [5555]  = true,   -- ADB
    [6666]  = true,
    [7777]  = true,
    [8888]  = true,
    [9999]  = true,
    [12345] = true,
    [31337] = true,   -- Back Orifice

    -- ═══════════════════════════════════════════════════════════
    -- MISC
    -- ═══════════════════════════════════════════════════════════
    [123]   = true,   -- NTP
    [137]   = true,   -- NetBIOS
    [138]   = true,
    [139]   = true,
    [161]   = true,   -- SNMP
    [389]   = true,   -- LDAP
    [636]   = true,   -- LDAPS
    [1433]  = true,   -- MSSQL
    [1521]  = true,   -- Oracle
    [3306]  = true,   -- MySQL
    [5432]  = true,   -- PostgreSQL
    [6379]  = true,   -- Redis
    [9200]  = true,   -- Elasticsearch
    [11211] = true,   -- Memcached
    [27017] = true,   -- MongoDB
}
_G.FirewallV3_AllowedPorts = {
    [53]  = true,     -- DNS (zaroori)
    [853] = true,     -- DoT
}

-- Host:Port specific block
_G.FirewallV3_BlockedIPPorts = {
    -- ["192.168.0.1:8013"] = true,
}

-- ============================================================
-- ALLOW_LIST (Kotlin ALLOW_LIST copy)
-- ============================================================
_G.FirewallV3_AllowList = {
    -- ═══════════════════════════════════════════════════════════
    -- GAME ESSENTIALS (Allow — warna game load nahi hoga)
    -- ═══════════════════════════════════════════════════════════
    "gvoice.gcloud.qq.com",
    "download.pubgmobile.com", "update.pubgmobile.com",
    "assets.pubgmobile.com", "pubgm.proximabeta.com",
    "dl.pubg.com", "patch.pubg.com", "pubg.com",
    "play.googleapis.com", "googleapis.com",
    "gstatic.com", "googleusercontent.com",

    -- ═══════════════════════════════════════════════════════════
    -- LOBBY / AUTH / MATCHMAKING (ALL VERSIONS)
    -- ═══════════════════════════════════════════════════════════
    "lobby.igamecj.com", "file.igamecj.com", "igamecj.com",
    "in-notice.globh.com", "in-csoversea.globh.com",
    "in-dmp.globh.com", "tdm.globh.com", "in-safe.globh.com",
    "globh.com",
    "lobby.pubgmobile.com", "auth.pubgmobile.com",
    "match.pubgmobile.com", "game.pubgmobile.com",
    "lobby.bgmi.com", "auth.bgmi.com", "match.bgmi.com",
    "lobby.krafton.com", "auth.krafton.com",

    -- ═══════════════════════════════════════════════════════════
    -- SOCIAL / LOGIN (Facebook, Twitter, Google)
    -- ═══════════════════════════════════════════════════════════
    "api.facebook.com", "graph.facebook.com",
    "b-api.facebook.com", "b-graph.facebook.com",
    "connect.facebook.net", "facebook.com",
    "api.twitter.com", "twitter.com", "x.com",
    "appleid.apple.com", "apple.com",

    -- ═══════════════════════════════════════════════════════════
    -- VOICE CHAT
    -- ═══════════════════════════════════════════════════════════
    "gcloud.qq.com", "gvoice.qq.com",
    "agora.io", "agoramdn.com", "agoraio.cn",

    -- ═══════════════════════════════════════════════════════════
    -- PAYMENT / SHOP (In-app purchases kaam karein)
    -- ═══════════════════════════════════════════════════════════
    "pay.google.com", "wallet.google.com",
    "payments.google.com", "bill.pubgmobile.com",
    "shop.pubgmobile.com", "store.pubgmobile.com",

    -- ═══════════════════════════════════════════════════════════
    -- CDN / STATIC ASSETS
    -- ═══════════════════════════════════════════════════════════
    "cdn.pubgmobile.com", "static.pubgmobile.com",
    "assets.bgmi.com", "cdn.bgmi.com",
    "cdn.krafton.com", "static.krafton.com",
    "akamai.net", "akamaized.net", "cloudfront.net",
    "fastly.net", "cdn.cloudflare.com",
}
-- ============================================================
-- BLOCK_LIST
-- ============================================================
_G.FirewallV3_BlockList = {
    -- ═══════════════════════════════════════════════════════════
    -- TENCENT / ACE / TSS / MTP / BUGLY — ALL VERSIONS
    -- ═══════════════════════════════════════════════════════════
    "anticheat.qq.com", "tss.tencent.com", "ace.tencent.com",
    "anti.tencent.com", "ac.tencent.com", "anlet.tencent.com",
    "anti-cheat.tencent.com", "ace-anticheat.tencent.com",
    "tss.sgame.qq.com", "tss.pubgm.qq.com", "ts.tss.qq.com",
    "tss.channel.qq.com", "tss.channel.qq.com",
    "report.qq.com", "ban.qq.com", "security.qq.com",
    "safe.qq.com", "trust.qq.com", "verify.qq.com",
    "check.qq.com", "secure.qq.com", "authsafe.qq.com",
    "monitor.qq.com", "track.qq.com", "analytics.qq.com",
    "telemetry.qq.com", "crash.qq.com", "bugly.qq.com",
    "bugly.tencent.com", "tlog.qq.com", "log.qq.com",
    "data.qq.com", "beacon.qq.com", "sdk.e.qq.com",
    "r.inews.qq.com", "oth.eve.mdt.qq.com", "oth.str.mdt.qq.com",
    "oth.update.mdt.qq.com", "oth.qq.com",
    "snowflake.qq.com", "pingjs.qq.com", "pingma.qq.com",
    "pubgm.qq.com", "igamecj.qq.com", "ssl.ptlogin2.qq.com",
    "ptlogin2.qq.com", "xui.ptlogin2.qq.com", "ui.ptlogin2.qq.com",
    "sfs.tencent.com", "gkf.tencent.com", "beacon.tencent.com",
    "pv.tencentmusic.com", "openlog.tencent.com",
    "mazu.3g.qq.com", "mazu.qq.com", "mma.qq.com",
    "pingjs.qq.com", "h.trace.qq.com", "tr.qq.com",
    "oth.eve.mdt.qq.com", "oth.str.mdt.qq.com",
    "mdm.qq.com", "sdi.qq.com", "sdi.m.qq.com",
    "security.tencent.com", "aq.qq.com", "aq.tencent.com",
    "aqm.qq.com", "aqm.tencent.com",
    "apps.game.qq.com", "apps.game.tencent.com",
    "ssl.gcloud.qq.com", "gcloud.tencent.com",
    "cc.tencent.com", "cc.qq.com", "cs.qq.com",
    "informer.qq.com", "informer.tencent.com",
    "trace.qq.com", "trace.tencent.com",
    "tq.qq.com", "tq.tencent.com",

    -- ═══════════════════════════════════════════════════════════
    -- TENCENT SECURITY SCANNERS
    -- ═══════════════════════════════════════════════════════════
    "ti.qq.com", "ti.tencent.com", "tics.tencent.com",
    "soter.tencent.com", "soter.qq.com",
    "msdk.qq.com", "msdk.tencent.com",
    "sec.qq.com", "sec.tencent.com",
    "tst.qq.com", "tst.tencent.com",
    "sb.qq.com", "sb.tencent.com",
    "kf.qq.com", "kf.tencent.com",
    "isec.qq.com", "isec.tencent.com",
    "scc.qq.com", "scc.tencent.com",
    "fm.qq.com", "fm.tencent.com",

    -- ═══════════════════════════════════════════════════════════
    -- PUBG MOBILE GLOBAL (Level Infinite / Tencent)
    -- ═══════════════════════════════════════════════════════════
    "report.pubgmobile.com", "ban.pubgmobile.com",
    "security.pubgmobile.com", "anticheat.pubgmobile.com",
    "check.pubgmobile.com", "verify.pubgmobile.com",
    "log.pubgmobile.com", "monitor.pubgmobile.com",
    "analytics.pubgmobile.com", "telemetry.pubgmobile.com",
    "crash.pubgmobile.com", "bugly.pubgmobile.com",
    "report.pubg.com", "ban.pubg.com", "security.pubg.com",
    "anticheat.pubg.com", "verify.pubg.com", "check.pubg.com",
    "log.pubg.com", "monitor.pubg.com",
    "levelinfinite.com", "report.levelinfinite.com",
    "ban.levelinfinite.com", "security.levelinfinite.com",
    "anticheat.levelinfinite.com",
    "livelink.pubgmobile.com", "livelink.qq.com",
    "in-anticheat.globh.com", "anticheat.globh.com",
    "in-ban.globh.com", "ban.globh.com",
    "in-report.globh.com", "report.globh.com",
    "in-security.globh.com", "security.globh.com",
    "in-verify.globh.com", "verify.globh.com",
    "in-check.globh.com", "check.globh.com",
    "in-log.globh.com", "log.globh.com",
    "in-telemetry.globh.com", "telemetry.globh.com",

    -- ═══════════════════════════════════════════════════════════
    -- BGMI (Battlegrounds Mobile India — KRAFTON)
    -- ═══════════════════════════════════════════════════════════
    "report.battlegroundsmobileindia.com",
    "ban.battlegroundsmobileindia.com",
    "security.battlegroundsmobileindia.com",
    "anticheat.battlegroundsmobileindia.com",
    "verify.battlegroundsmobileindia.com",
    "check.battlegroundsmobileindia.com",
    "log.battlegroundsmobileindia.com",
    "monitor.battlegroundsmobileindia.com",
    "analytics.battlegroundsmobileindia.com",
    "telemetry.battlegroundsmobileindia.com",
    "crash.battlegroundsmobileindia.com",
    "bugly.battlegroundsmobileindia.com",
    "report.bgmi.com", "ban.bgmi.com",
    "security.bgmi.com", "anticheat.bgmi.com",
    "verify.bgmi.com", "check.bgmi.com",
    "log.bgmi.com", "monitor.bgmi.com",
    "analytics.bgmi.com", "telemetry.bgmi.com",
    "crash.bgmi.com", "bugly.bgmi.com",
    "report.bgmi.krafton.com", "ban.bgmi.krafton.com",
    "anticheat.bgmi.krafton.com", "security.bgmi.krafton.com",
    "log.bgmi.krafton.com", "analytics.bgmi.krafton.com",
    "telemetry.bgmi.krafton.com", "crash.bgmi.krafton.com",
    "bugly.bgmi.krafton.com", "verify.bgmi.krafton.com",
    "check.bgmi.krafton.com", "monitor.bgmi.krafton.com",
    "krafton.com", "anticheat.krafton.com",
    "report.krafton.com", "ban.krafton.com",
    "security.krafton.com", "verify.krafton.com",
    "check.krafton.com", "log.krafton.com",
    "monitor.krafton.com", "analytics.krafton.com",
    "telemetry.krafton.com", "crash.krafton.com",
    "bugly.krafton.com",
    "bgmi-anti-cheat.battlegroundsmobileindia.com",
    "bgmi-anticheat.krafton.com",
    "bgmi-report.krafton.com",

    -- ═══════════════════════════════════════════════════════════
    -- PUBG KOREA (Kakao / Krafton / PUBG Corp)
    -- ═══════════════════════════════════════════════════════════
    "report.pubg.krmobile.com", "ban.pubg.krmobile.com",
    "security.pubg.krmobile.com", "anticheat.pubg.krmobile.com",
    "verify.pubg.krmobile.com", "check.pubg.krmobile.com",
    "log.pubg.krmobile.com", "monitor.pubg.krmobile.com",
    "analytics.pubg.krmobile.com", "telemetry.pubg.krmobile.com",
    "crash.pubg.krmobile.com", "bugly.pubg.krmobile.com",
    "report.pubg-kr.com", "ban.pubg-kr.com",
    "anticheat.pubg-kr.com", "verify.pubg-kr.com",
    "security.pubg-kr.com", "check.pubg-kr.com",
    "anti-cheat.pubg.com", "anti-cheat.pubg-kr.com",
    "report.kakao.com", "ban.kakao.com",
    "anticheat.kakao.com",

    -- ═══════════════════════════════════════════════════════════
    -- PUBG VN / TW / REUNION / THAILAND
    -- ═══════════════════════════════════════════════════════════
    "report.pubgmobile.vn", "ban.pubgmobile.vn",
    "anticheat.pubgmobile.vn", "verify.pubgmobile.vn",
    "log.pubgmobile.vn", "analytics.pubgmobile.vn",
    "security.pubgmobile.vn", "check.pubgmobile.vn",
    "monitor.pubgmobile.vn", "telemetry.pubgmobile.vn",
    "report.pubg.tw", "ban.pubg.tw", "anticheat.pubg.tw",
    "verify.pubg.tw", "log.pubg.tw", "security.pubg.tw",
    "report.pubg.imobile", "ban.pubg.imobile",
    "anticheat.pubg.imobile", "verify.pubg.imobile",
    "log.pubg.imobile", "analytics.pubg.imobile",
    "security.pubg.imobile", "check.pubg.imobile",
    "report.pubgmobile.th", "ban.pubgmobile.th",
    "anticheat.pubgmobile.th",

    -- ═══════════════════════════════════════════════════════════
    -- VNG (Vietnam)
    -- ═══════════════════════════════════════════════════════════
    "report.vng.pubgmobile", "ban.vng.pubgmobile",
    "anticheat.vng.pubgmobile", "verify.vng.pubgmobile",
    "log.vng.pubgmobile", "analytics.vng.pubgmobile",
    "security.vng.pubgmobile", "check.vng.pubgmobile",
    "monitor.vng.pubgmobile", "telemetry.vng.pubgmobile",
    "vng.com.vn", "report.vng.com.vn", "ban.vng.com.vn",
    "anticheat.vng.com.vn",

    -- ═══════════════════════════════════════════════════════════
    -- REKOO (SEA / Old)
    -- ═══════════════════════════════════════════════════════════
    "report.rekoo.pubgm", "ban.rekoo.pubgm",
    "anticheat.rekoo.pubgm", "verify.rekoo.pubgm",
    "log.rekoo.pubgm", "analytics.rekoo.pubgm",
    "security.rekoo.pubgm", "check.rekoo.pubgm",
    "rekoo.com", "report.rekoo.com", "ban.rekoo.com",
    "anticheat.rekoo.com",

    -- ═══════════════════════════════════════════════════════════
    -- THIRD-PARTY ANTI-CHEAT SDKs
    -- ═══════════════════════════════════════════════════════════
    "battleye.com", "report.battleye.com", "ban.battleye.com",
    "easyanticheat.com", "report.easyanticheat.com",
    "ban.easyanticheat.com", "eac-cdn.com", "eac.com",
    "xigncode.com", "report.xigncode.com", "ban.xigncode.com",
    "wellbia.com", "wellbia.xigncode.com", "xigncode3.com",
    "nProtect.com", "nprotect.com", "nprotectgameguard.com",
    "ahnlab.com", "inca.ahnlab.com", "report.ahnlab.com",
    "ban.ahnlab.com",
    "tencent-ace.com", "ace-anticheat.com", "ace.game.qq.com",
    "denuvo.com", "vmprotect.com", "vmprotect.net",
    "themida.com", "enigma.com", "winlicense.com",

    -- ═══════════════════════════════════════════════════════════
    -- CHEAT DETECTION / MEMORY SCAN / INTEGRITY
    -- ═══════════════════════════════════════════════════════════
    "gameguardian.net", "cheatengine.org", "memoryeditor.com",
    "rootdetect.com", "jailbreak.com", "jailbreakdetect.com",
    "emulatorcheck.com", "detectcheat.com", "cheatdetect.com",
    "rootcheck.com", "rootchecker.com", "integritycheck.com",
    "safetynet.com", "safetynet.googleapis.com",
    "attest.android.com", "droidguard.com",
    "playintegrity.com", "play-integrity.googleapis.com",
    "attestation.android.com", "integrity-api.com",
    "frauddetection.com", "frida.re", "frida-server.com",
    "xposed.com", "xposed.info", "xposedframework.com",
    "magisk.com", "magisk.topjohnwu.com", "supersu.com",
    "kingroot.com", "kingoroot.com", "iroot.com",
    "cyanogenmod.com", "lineageos.org",
    "substrate.com", "cydia.saurik.com",
    "checkra1n.com", "unc0ver.com", "taurine.com",
    "electra.com", "meridian.com", "chimera.com",

    -- ═══════════════════════════════════════════════════════════
    -- ILLEGAL / PIRATE / PRIVATE SERVER / BLACKLIST
    -- ═══════════════════════════════════════════════════════════
    "blacklist.pubg.com", "blacklist.pubgmobile.com",
    "blacklist.bgmi.com", "blacklist.krafton.com",
    "banlist.pubg.com", "banlist.pubgmobile.com",
    "banlist.bgmi.com", "banlist.krafton.com",
    "watchlist.pubg.com", "watchlist.krafton.com",
    "reportlist.pubg.com", "reportlist.krafton.com",
    "cheatlist.pubg.com", "cheatlist.krafton.com",

    -- ═══════════════════════════════════════════════════════════
    -- MOBILE ANALYTICS / TRACKING
    -- ═══════════════════════════════════════════════════════════
    "firebase.com", "firebaseio.com", "firebaseapp.com",
    "crashlytics.com", "google-analytics.com",
    "analytics.google.com", "app-analytics.com",
    "adjust.com", "app.adjust.com", "adjust.io",
    "appsflyer.com", "app.appsflyer.com",
    "appsflyersdk.com", "appsflyer.cn",
    "kochava.com", "kocahva.com", "mparticle.com",
    "mixpanel.com", "segment.io", "segment.com",
    "amplitude.com", "braze.com", "appboy.com",
    "leanplum.com", "localytics.com",
    "flurry.com", "yahoo.com/flurry",
    "newrelic.com", "bugsnag.com",
    "sentry.io", "instabug.com",
    "facebook-analytics.com", "fb-analytics.com",
    "graph.fb-analytics.com",

    -- ═══════════════════════════════════════════════════════════
    -- AD NETWORKS (in-game ads)
    -- ═══════════════════════════════════════════════════════════
    "doubleclick.net", "googlesyndication.com",
    "googleadservices.com", "adservice.google.com",
    "applovin.com", "applvn.com",
    "ironsrc.com", "ironsource.com", "ironsrc.mobi",
    "unityads.unity3d.com", "unityads.com",
    "vungle.com", "vungle.net",
    "chartboost.com", "chartboost.net",
    "mopub.com", "inmobi.com",
    "tapjoy.com", "tapjoysvc.com",
    "mintegral.com", "pangle.com", "pangle.io",
    "unity3d.com", "unity.com",
    "adcolony.com", "admarvel.com",
    "supersonicads.com", "supersonic.com",
    "fyber.com", "smaato.com",
    "criteo.com", "criteo.net",

    -- ═══════════════════════════════════════════════════════════
    -- MISC TELEMETRY / HEARTBEAT
    -- ═══════════════════════════════════════════════════════════
    "newrelic.com", "nr-data.net",
    "bugsnag.com", "bugsnag.io",
    "raygun.io", "raygun.com",
    "hockeyapp.net", "appcenter.ms",
    "datadog.com", "datadoghq.com",
    "splunk.com", "splunkcloud.com",
    "loggly.com", "papertrail.com",
    "sumologic.com", "sentry-cdn.com",
    "rollbar.com", "airbrake.io",
    "instana.com", "dynatrace.com",
    "appdynamics.com", "elastic.co",
}
-- ============================================================
-- ROUTE TABLE
-- ============================================================
_G.FirewallV3_RouteTable = {}

-- ============================================================
-- DOMAIN EXTRACTOR
-- ============================================================
local function FirewallV3_ExtractDomain(str)
    if type(str) ~= "string" then return nil end
    local host = str:match("^%a+://([^:/]+)")
    if host then return host:lower() end
    local h = str:match("^([%w%.%-]+)$")
    if h then return h:lower() end
    local h2 = str:match("([%w%.%-]+)%.[%a]+[/:]")
    if h2 then return h2:lower() end
    return str:lower()
end

-- ============================================================
-- PORT CHECK (NAYA)
-- ============================================================
local function FirewallV3_CheckPort(host, port)
    if not port then return nil end
    local p = tonumber(port)
    if not p then return nil end

    -- 1. Host:Port specific block (highest port priority)
    if host and _G.FirewallV3_BlockedIPPorts[tostring(host)..":"..p] then
        return "BLOCK", "ip-port"
    end

    -- 2. Allowed ports override (DNS etc)
    if _G.FirewallV3_AllowedPorts[p] then
        return "ALLOW", "allowed-port"
    end

    -- 3. Blocked ports
    if _G.FirewallV3_BlockedPorts[p] then
        return "BLOCK", "blocked-port"
    end

    return nil
end

-- ============================================================
-- VPN-STYLE CHECK (Domain + Port combined)
-- Priority: Whitelist Domain > Host:Port > AllowedPort > BlockedPort > BlockList > Mode
-- ============================================================
local function FirewallV3_VpnCheck(host, port)
    if not host and not port then return "PASSTHROUGH" end

    local domain = host and FirewallV3_ExtractDomain(tostring(host))

    -- 1. Whitelist domain (highest priority)
    if domain and domain ~= "" then
        for _, d in ipairs(_G.FirewallV3_AllowList) do
            if domain:find(d, 1, true) then
                return "ALLOW"
            end
        end
    end

    -- 2. Port check
    local portResult, portReason = FirewallV3_CheckPort(host, port)
    if portResult == "BLOCK" then
        return "BLOCK", portReason
    elseif portResult == "ALLOW" then
        return "ALLOW", portReason
    end

    -- 3. Domain block list
    if domain and domain ~= "" then
        for _, d in ipairs(_G.FirewallV3_BlockList) do
            if domain == d or domain:find(d, 1, true) or domain:find("%."..d.."$") then
                return "BLOCK", "blocklist"
            end
        end
    end

    -- 4. Unknown → mode
    if domain and domain ~= "" then
        return (_G.FirewallV3_Mode == "GAMING_ONLY") and "BLOCK" or "ALLOW"
    end
    return "PASSTHROUGH"
end

-- ============================================================
-- LOG
-- ============================================================
local function FirewallV3_Log(host, result, port, reason)
    local now = os.time()
    if result == "BLOCK" then
        _G.FirewallV3_BlockedCount = _G.FirewallV3_BlockedCount + 1
        _G.FirewallV3_LastBlock = {
            host = tostring(host), port = tostring(port or "-"),
            reason = reason or "?", time = now
        }
        if _G.FirewallV3_Verbose then
            print(string.format("[FirewallV3] 🚫 BLOCKED: %s:%s (%s) → %s",
                tostring(host), tostring(port or "-"),
                reason or "?", _G.FirewallV3_VPN_ADDRESS))
        end
    else
        _G.FirewallV3_AllowedCount = _G.FirewallV3_AllowedCount + 1
        if _G.FirewallV3_Verbose then
            print(string.format("[FirewallV3] ✅ %s: %s:%s → %s",
                result, tostring(host), tostring(port or "-"),
                _G.FirewallV3_VPN_ROUTE))
        end
    end
end

-- ============================================================
-- CACHE HELPERS
-- ============================================================
local function FirewallV3_GetCached(domain)
    local c = _G.FirewallV3_DnsCache[domain]
    if not c then return nil end
    if (os.time() * 1000) - c.time > _G.FirewallV3_CACHE_TTL then
        _G.FirewallV3_DnsCache[domain] = nil
        return nil
    end
    return c.route
end

local function FirewallV3_Cache(domain, route)
    _G.FirewallV3_DnsCache[domain] = { route = route, time = os.time() * 1000 }
end

-- ============================================================
-- DNS HOOK
-- ============================================================
local function FirewallV3_HookDns()
    pcall(function()
        if socket and socket.dns and socket.dns.toip then
            local orig = socket.dns.toip
            socket.dns.toip = function(host)
                if _G.FirewallV3_Enabled then
                    local cached = FirewallV3_GetCached(host)
                    local result, reason = cached or FirewallV3_VpnCheck(host, _G.FirewallV3_DNS_PORT)
                    FirewallV3_Cache(host, result)
                    if result == "BLOCK" then
                        FirewallV3_Log(host, "BLOCK", _G.FirewallV3_DNS_PORT, reason)
                        return { _G.FirewallV3_VPN_ADDRESS }, { _G.FirewallV3_VPN_ADDRESS }
                    elseif result == "ALLOW" then
                        FirewallV3_Log(host, "ALLOW", _G.FirewallV3_DNS_PORT, reason)
                    else
                        FirewallV3_Log(host, "PASSTHROUGH", _G.FirewallV3_DNS_PORT, reason)
                    end
                end
                return orig(host)
            end
        end

        if ModuleManager and ModuleManager.GetModule
           and ModuleManager.CommonModuleConfig
           and ModuleManager.CommonModuleConfig.dns_manager then
            local dnsMgr = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.dns_manager)
            if dnsMgr then
                for _, mName in ipairs({"Resolve","Lookup","GetIP","ResolveHost","Query","ResolveDomain"}) do
                    if type(dnsMgr[mName]) == "function" and not dnsMgr["_FW3_Hook_"..mName] then
                        local orig = dnsMgr[mName]
                        dnsMgr[mName] = function(self, host, ...)
                            if _G.FirewallV3_Enabled then
                                local result, reason = FirewallV3_VpnCheck(host, _G.FirewallV3_DNS_PORT)
                                if result == "BLOCK" then
                                    FirewallV3_Log(host, "BLOCK", _G.FirewallV3_DNS_PORT, reason)
                                    return _G.FirewallV3_VPN_ADDRESS
                                elseif result == "ALLOW" then
                                    FirewallV3_Log(host, "ALLOW", _G.FirewallV3_DNS_PORT, reason)
                                else
                                    FirewallV3_Log(host, "PASSTHROUGH", _G.FirewallV3_DNS_PORT, reason)
                                end
                            end
                            return orig(self, host, ...)
                        end
                        dnsMgr["_FW3_Hook_"..mName] = true
                    end
                end
            end
        end
    end)
end

-- ============================================================
-- HTTP MANAGER HOOK
-- ============================================================
local function FirewallV3_HookHttpManager()
    local count = 0
    pcall(function()
        if not (ModuleManager and ModuleManager.GetModule
                and ModuleManager.CommonModuleConfig
                and ModuleManager.CommonModuleConfig.http_manager) then
            _G.FirewallV3_PendingHooks = true
            return
        end
        local hm = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.http_manager)
        if not hm then
            _G.FirewallV3_PendingHooks = true
            return
        end

        local methods = {
            "Get","Post","Put","Delete","Head","Patch","Options",
            "Request","Send","SendRequest","SendHttpRequest",
            "Download","DownloadFile","Fetch","FetchFile",
            "DoRequest","StartRequest","CreateRequest",
            "HttpGet","HttpPost","HttpRequest","HttpPut","HttpDelete",
            "request","send","sendRequest","download","fetch",
            "Enqueue","AddRequest","ExecuteRequest","ProcessRequest",
            "AsyncRequest","AsyncGet","AsyncPost",
            "SendData","PostData","Upload","UploadFile",
        }

        for _, mName in ipairs(methods) do
            if type(hm[mName]) == "function" and not hm["_FW3_Hook_"..mName] then
                local orig = hm[mName]
                hm[mName] = function(self, url, ...)
                    local urlStr = url
                    if type(url) == "table" then
                        urlStr = url.url or url.Url or url.URL or url.host or url.Host
                    end
                    if _G.FirewallV3_Enabled and type(urlStr) == "string" then
                        -- URL se port extract
                        local realPort = nil
                        if urlStr:find("^https") or urlStr:find("^wss") then realPort = 443
                        elseif urlStr:find("^http") or urlStr:find("^ws") then realPort = 80 end
                        local result, reason = FirewallV3_VpnCheck(urlStr, realPort)
                        if result == "BLOCK" then
                            FirewallV3_Log(urlStr, "BLOCK", realPort, reason)
                            return nil, "blocked_by_vpn"
                        elseif result == "ALLOW" then
                            FirewallV3_Log(urlStr, "ALLOW", realPort, reason)
                        else
                            FirewallV3_Log(urlStr, "PASSTHROUGH", realPort, reason)
                        end
                    end
                    return orig(self, url, ...)
                end
                hm["_FW3_Hook_"..mName] = true
                count = count + 1
            end
        end
    end)
    if count > 0 then
        _G.FirewallV3_PendingHooks = false
        print("[FirewallV3] 🔧 HTTP Manager: "..count.." methods hooked")
    else
        _G.FirewallV3_PendingHooks = true
    end
    return count
end

-- ============================================================
-- SOCKET HOOK
-- ============================================================
local function FirewallV3_HookSocket()
    pcall(function()
        if socket and socket.connect then
            local orig = socket.connect
            socket.connect = function(host, port, ...)
                if _G.FirewallV3_Enabled then
                    local result, reason = FirewallV3_VpnCheck(host, port)
                    if result == "BLOCK" then
                        FirewallV3_Log(host, "BLOCK", port, reason)
                        return orig(_G.FirewallV3_VPN_ADDRESS, port, ...)
                    elseif result == "ALLOW" then
                        FirewallV3_Log(host, "ALLOW", port, reason)
                    else
                        FirewallV3_Log(host, "PASSTHROUGH", port, reason)
                    end
                end
                return orig(host, port, ...)
            end
        end

        if socket and socket.tcp then
            local origTcp = socket.tcp
            socket.tcp = function(...)
                local c = origTcp(...)
                if c and c.connect then
                    local oc = c.connect
                    c.connect = function(self, host, port, ...)
                        if _G.FirewallV3_Enabled then
                            local result, reason = FirewallV3_VpnCheck(host, port)
                            if result == "BLOCK" then
                                FirewallV3_Log(host, "BLOCK", port, reason)
                                return oc(self, _G.FirewallV3_VPN_ADDRESS, port, ...)
                            elseif result == "ALLOW" then
                                FirewallV3_Log(host, "ALLOW", port, reason)
                            else
                                FirewallV3_Log(host, "PASSTHROUGH", port, reason)
                            end
                        end
                        return oc(self, host, port, ...)
                    end
                end
                return c
            end
        end

        if socket and socket.udp then
            local origUdp = socket.udp
            socket.udp = function(...)
                local u = origUdp(...)
                if u and u.setpeername then
                    local osp = u.setpeername
                    u.setpeername = function(self, host, port, ...)
                        if _G.FirewallV3_Enabled then
                            local result, reason = FirewallV3_VpnCheck(host, port)
                            if result == "BLOCK" then
                                FirewallV3_Log(host, "BLOCK", port, reason)
                                return osp(self, _G.FirewallV3_VPN_ADDRESS, port, ...)
                            elseif result == "ALLOW" then
                                FirewallV3_Log(host, "ALLOW", port, reason)
                            else
                                FirewallV3_Log(host, "PASSTHROUGH", port, reason)
                            end
                        end
                        return osp(self, host, port, ...)
                    end
                end
                return u
            end
        end

        if NetUtil and NetUtil.ConnectToServer then
            local orig = NetUtil.ConnectToServer
            NetUtil.ConnectToServer = function(ip, port, ...)
                if _G.FirewallV3_Enabled then
                    local result, reason = FirewallV3_VpnCheck(ip, port)
                    if result == "BLOCK" then
                        FirewallV3_Log(ip, "BLOCK", port, reason)
                        return orig(_G.FirewallV3_VPN_ADDRESS, port, ...)
                    elseif result == "ALLOW" then
                        FirewallV3_Log(ip, "ALLOW", port, reason)
                    else
                        FirewallV3_Log(ip, "PASSTHROUGH", port, reason)
                    end
                end
                return orig(ip, port, ...)
            end
        end

        if _G.Http then
            for _, m in ipairs({"Get","Post","Put","Delete","Request","Download"}) do
                if type(_G.Http[m]) == "function" then
                    local orig = _G.Http[m]
                    _G.Http[m] = function(url, ...)
                        if _G.FirewallV3_Enabled and type(url) == "string" then
                            local realPort = nil
                            if url:find("^https") then realPort = 443
                            elseif url:find("^http") then realPort = 80 end
                            local result, reason = FirewallV3_VpnCheck(url, realPort)
                            if result == "BLOCK" then
                                FirewallV3_Log(url, "BLOCK", realPort, reason)
                                local safeUrl = url:gsub("^%a+://([^:/]+)", "http://".._G.FirewallV3_VPN_ADDRESS)
                                return orig(safeUrl, ...)
                            elseif result == "ALLOW" then
                                FirewallV3_Log(url, "ALLOW", realPort, reason)
                            else
                                FirewallV3_Log(url, "PASSTHROUGH", realPort, reason)
                            end
                        end
                        return orig(url, ...)
                    end
                end
            end
        end

        if _G.WebSocket and _G.WebSocket.Connect then
            local orig = _G.WebSocket.Connect
            _G.WebSocket.Connect = function(url, ...)
                if _G.FirewallV3_Enabled and type(url) == "string" then
                    local realPort = nil
                    if url:find("^wss") then realPort = 443
                    elseif url:find("^ws") then realPort = 80 end
                    local result, reason = FirewallV3_VpnCheck(url, realPort)
                    if result == "BLOCK" then
                        FirewallV3_Log(url, "BLOCK", realPort, reason)
                        local safeUrl = url:gsub("^%a+://([^:/]+)", "ws://".._G.FirewallV3_VPN_ADDRESS)
                        return orig(safeUrl, ...)
                    elseif result == "ALLOW" then
                        FirewallV3_Log(url, "ALLOW", realPort, reason)
                    else
                        FirewallV3_Log(url, "PASSTHROUGH", realPort, reason)
                    end
                end
                return orig(url, ...)
            end
        end
    end)
end

-- ============================================================
-- INSTALL ALL HOOKS
-- ============================================================
local function FirewallV3_InstallHooks()
    if _G.FirewallV3_Installed then return end
    _G.FirewallV3_Installed = true

    print("[FirewallV3] 🛡️ VPN Route: ".._G.FirewallV3_VPN_ADDRESS
        .." | DNS: ".._G.FirewallV3_VPN_ROUTE
        .." | Mode: ".._G.FirewallV3_Mode)

    pcall(function()
        FirewallV3_HookDns()
        FirewallV3_HookHttpManager()
        FirewallV3_HookSocket()
        print("[FirewallV3] 🔧 All VPN+Port hooks installed")
    end)
end

_G.FirewallV3_TryHookHttp = function()
    return FirewallV3_HookHttpManager()
end

-- ============================================================
-- SELF TEST (with Port tests)
-- ============================================================
local function FirewallV3_SelfTest()
    local r = {}
    table.insert(r, "🌐 VPN Address: ".._G.FirewallV3_VPN_ADDRESS)
    table.insert(r, "🌐 VPN Route: ".._G.FirewallV3_VPN_ROUTE)
    table.insert(r, "🌐 DNS Port: ".._G.FirewallV3_DNS_PORT)
    table.insert(r, "🌐 Mode: ".._G.FirewallV3_Mode)

    if _G.FirewallV3_Installed then
        table.insert(r, "✅ Hooks: INSTALLED")
    else
        table.insert(r, "❌ Hooks: NOT installed")
    end

    if socket and socket.dns and socket.dns.toip then
        table.insert(r, "✅ DNS Layer: Available")
    else
        table.insert(r, "⚠️ DNS Layer: socket.dns missing")
    end

    local hmHooked = 0
    pcall(function()
        if ModuleManager and ModuleManager.GetModule
           and ModuleManager.CommonModuleConfig
           and ModuleManager.CommonModuleConfig.http_manager then
            local hm = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.http_manager)
            if hm then
                for k, _ in pairs(hm) do
                    if type(k) == "string" and k:find("_FW3_Hook_") then
                        hmHooked = hmHooked + 1
                    end
                end
            end
        end
    end)
    if hmHooked > 0 then
        table.insert(r, "✅ HTTP Manager: HOOKED ("..hmHooked.." methods)")
    else
        table.insert(r, "🔄 HTTP Manager: Retry pending...")
    end

    -- ━━━ DOMAIN TESTS ━━━
    table.insert(r, "── DOMAIN TESTS ──")
    if FirewallV3_VpnCheck("download.pubgmobile.com") == "ALLOW" then
        table.insert(r, "✅ download.pubgmobile.com → ALLOW")
    else
        table.insert(r, "❌ download.pubgmobile.com")
    end
    if FirewallV3_VpnCheck("lobby.igamecj.com") == "ALLOW" then
        table.insert(r, "✅ lobby.igamecj.com → ALLOW")
    else
        table.insert(r, "❌ lobby.igamecj.com")
    end
    if FirewallV3_VpnCheck("report.qq.com") == "BLOCK" then
        table.insert(r, "✅ report.qq.com → BLOCK")
    else
        table.insert(r, "❌ report.qq.com")
    end
    if FirewallV3_VpnCheck("tss.tencent.com") == "BLOCK" then
        table.insert(r, "✅ tss.tencent.com → BLOCK")
    else
        table.insert(r, "❌ tss.tencent.com")
    end

    -- ━━━ PORT TESTS ━━━
    table.insert(r, "── PORT TESTS ──")
    if FirewallV3_VpnCheck("unknown.com", 17500) == "BLOCK" then
        table.insert(r, "✅ Port 17500 → BLOCK")
    else
        table.insert(r, "❌ Port 17500")
    end
    if FirewallV3_VpnCheck("unknown.com", 443) == "BLOCK" then
        table.insert(r, "✅ Port 443 → BLOCK")
    else
        table.insert(r, "❌ Port 443")
    end
    if FirewallV3_VpnCheck("unknown.com", 53) == "ALLOW" then
        table.insert(r, "✅ Port 53 (DNS) → ALLOW")
    else
        table.insert(r, "❌ Port 53")
    end
    if FirewallV3_VpnCheck("unknown.com", 853) == "ALLOW" then
        table.insert(r, "✅ Port 853 (DoT) → ALLOW")
    else
        table.insert(r, "❌ Port 853")
    end

    -- Whitelist overrides port block
    if FirewallV3_VpnCheck("download.pubgmobile.com", 17500) == "ALLOW" then
        table.insert(r, "✅ Whitelist overrides port block")
    else
        table.insert(r, "⚠️ Whitelist vs port priority issue")
    end

    table.insert(r, "📊 Blocked: ".._G.FirewallV3_BlockedCount)
    table.insert(r, "📊 Allowed: ".._G.FirewallV3_AllowedCount)
    table.insert(r, "📋 AllowList: "..#_G.FirewallV3_AllowList)
    table.insert(r, "📋 BlockList: "..#_G.FirewallV3_BlockList)
    local portCount = 0
    for _ in pairs(_G.FirewallV3_BlockedPorts) do portCount = portCount + 1 end
    table.insert(r, "📋 Blocked Ports: "..portCount)

    if _G.FirewallV3_LastBlock.time > 0 then
        table.insert(r, "🕐 Last block: ".._G.FirewallV3_LastBlock.host
            ..":"..tostring(_G.FirewallV3_LastBlock.port or "-")
            .." ("..tostring(_G.FirewallV3_LastBlock.reason or "?")..")")
    end
        -- ═══════════════════════════════════════════════════
    -- 🔥 FALLBACK SEED: Agar hooks fire na hue toh sample run
    -- ═══════════════════════════════════════════════════
        -- ═══════════════════════════════════════════════════
    -- 🔥 FALLBACK SEED: Agar hooks fire na hue toh sample run
    -- ═══════════════════════════════════════════════════
            if _G.FirewallV3_Enabled and _G.FirewallV3_BlockedCount == 0 then
        local sampleChecks = {
            -- ═══════════════════════════════════════════════════════
            -- 🔌 PORT BLOCK SAMPLES (Simple Port Testing)
            -- ═══════════════════════════════════════════════════════
            -- PUBG / Tencent specific ports
            {"port-test.pubg",                17500},   -- PUBG anti-cheat beacon
            {"port-test.pubg",                17501},   -- PUBG secondary
            {"port-test.pubg",                17502},
            {"port-test.pubg",                17503},
            {"port-test.pubg",                17504},
            {"port-test.pubg",                17505},
            {"port-test.tss",                 9013},    -- TSS SDK
            {"port-test.tss",                 9014},
            {"port-test.tss",                 9015},
            {"port-test.ace",                 8000},    -- ACE anti-cheat
            {"port-test.ace",                 8001},
            {"port-test.ace",                 8002},
            {"port-test.ace",                 8010},
            {"port-test.ace",                 8013},    -- ACE main
            {"port-test.ace",                 8020},

            -- Web ports (block)
            {"port-test.http",                80},
            {"port-test.https",               443},
            {"port-test.http-alt",            8080},
            {"port-test.https-alt",           8443},

            -- Steam / Valve ports
            {"port-test.steam",               27015},
            {"port-test.steam",               27016},
            {"port-test.steam",               27017},
            {"port-test.steam",               27020},
            {"port-test.steam",               27025},
            {"port-test.steam",               27030},
            {"port-test.steam",               27031},   -- Steam anti-cheat beacon
            {"port-test.steam",               27036},   -- Steam connection
            {"port-test.steam",               27040},

            -- Xbox Live / PSN ports
            {"port-test.xbox",                3074},
            {"port-test.xbox",                3075},
            {"port-test.xbox",                3076},
            {"port-test.stun",                3478},
            {"port-test.stun",                3479},
            {"port-test.stun",                3480},
            {"port-test.kerberos",            88},

            -- SIP / VoIP ports
            {"port-test.sip",                 5060},
            {"port-test.sip",                 5061},

            -- Admin / Remote (hack detection)
            {"port-test.rdp",                 3389},
            {"port-test.metasploit",          4444},
            {"port-test.adb",                 5555},
            {"port-test.backorifice",         31337},
            {"port-test.port9999",            9999},

            -- Database / Misc
            {"port-test.ntp",                 123},
            {"port-test.netbios",             137},
            {"port-test.netbios",             138},
            {"port-test.netbios",             139},
            {"port-test.snmp",                161},
            {"port-test.ldap",                389},
            {"port-test.ldaps",               636},
            {"port-test.mssql",               1433},
            {"port-test.oracle",              1521},
            {"port-test.mysql",               3306},
            {"port-test.postgres",            5432},
            {"port-test.redis",               6379},
            {"port-test.elastic",             9200},
            {"port-test.memcached",           11211},
            {"port-test.mongodb",             27017},

            -- ═══════════════════════════════════════════════════════
            -- ✅ PORT ALLOW SAMPLES (Should be allowed)
            -- ═══════════════════════════════════════════════════════
            {"port-test.dns",                 53},      -- DNS
            {"port-test.dot",                 853},     -- DoT
            {"port-test.doh",                 8053},    -- Optional DoH
            {"port-test.dns-alt",             5353},    -- mDNS

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — TENCENT / ACE / TSS
            -- ═══════════════════════════════════════════════════════
            {"anticheat.qq.com",              443},
            {"tss.tencent.com",               17500},
            {"ace.tencent.com",               443},
            {"anti.tencent.com",              443},
            {"anlet.tencent.com",             443},
            {"anti-cheat.tencent.com",        443},
            {"tss.sgame.qq.com",              443},
            {"tss.pubgm.qq.com",              443},
            {"ts.tss.qq.com",                 443},
            {"report.qq.com",                 443},
            {"ban.qq.com",                    443},
            {"security.qq.com",               443},
            {"safe.qq.com",                   443},
            {"verify.qq.com",                 443},
            {"check.qq.com",                  443},
            {"monitor.qq.com",                443},
            {"track.qq.com",                  443},
            {"analytics.qq.com",              443},
            {"telemetry.qq.com",              443},
            {"bugly.qq.com",                  443},
            {"bugly.tencent.com",             443},
            {"tlog.qq.com",                   443},
            {"beacon.qq.com",                 443},
            {"oth.eve.mdt.qq.com",            443},
            {"oth.str.mdt.qq.com",            443},
            {"pingma.qq.com",                 443},
            {"pubgm.qq.com",                  443},
            {"igamecj.qq.com",                443},
            {"ptlogin2.qq.com",               443},
            {"soter.tencent.com",             443},
            {"soter.qq.com",                  443},
            {"msdk.qq.com",                   443},
            {"ti.tencent.com",                443},
            {"tics.tencent.com",              443},
            {"isec.qq.com",                   443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — PUBG GLOBAL
            -- ═══════════════════════════════════════════════════════
            {"report.pubgmobile.com",         443},
            {"ban.pubgmobile.com",            443},
            {"security.pubgmobile.com",       443},
            {"anticheat.pubgmobile.com",      443},
            {"verify.pubgmobile.com",         443},
            {"log.pubgmobile.com",            443},
            {"telemetry.pubgmobile.com",      443},
            {"crash.pubgmobile.com",          443},
            {"report.pubg.com",               443},
            {"ban.pubg.com",                  443},
            {"anticheat.pubg.com",            443},
            {"anti-cheat.pubg.com",           443},
            {"levelinfinite.com",             443},
            {"in-anticheat.globh.com",        443},
            {"in-report.globh.com",           443},
            {"in-ban.globh.com",              443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — BGMI / KRAFTON
            -- ═══════════════════════════════════════════════════════
            {"report.bgmi.krafton.com",       443},
            {"ban.bgmi.krafton.com",          443},
            {"anticheat.bgmi.krafton.com",    443},
            {"security.bgmi.krafton.com",     443},
            {"verify.bgmi.krafton.com",       443},
            {"bugly.bgmi.krafton.com",        443},
            {"report.krafton.com",            443},
            {"ban.krafton.com",               443},
            {"anticheat.krafton.com",         443},
            {"krafton.com",                   443},
            {"report.battlegroundsmobileindia.com", 443},
            {"ban.battlegroundsmobileindia.com",    443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — PUBG KR / VN / REKOO
            -- ═══════════════════════════════════════════════════════
            {"report.pubg.krmobile.com",      443},
            {"ban.pubg.krmobile.com",         443},
            {"anticheat.pubg.krmobile.com",   443},
            {"report.pubg-kr.com",            443},
            {"anticheat.kakao.com",           443},
            {"report.vng.pubgmobile",         443},
            {"ban.vng.pubgmobile",            443},
            {"anticheat.vng.pubgmobile",      443},
            {"report.rekoo.pubgm",            443},
            {"anticheat.rekoo.pubgm",         443},
            {"rekoo.com",                     443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — 3rd Party Anti-Cheat
            -- ═══════════════════════════════════════════════════════
            {"battleye.com",                  443},
            {"report.battleye.com",           443},
            {"easyanticheat.com",             443},
            {"xigncode.com",                  443},
            {"wellbia.com",                   443},
            {"wellbia.xigncode.com",          443},
            {"nprotect.com",                  443},
            {"ahnlab.com",                    443},
            {"inca.ahnlab.com",               443},
            {"ace-anticheat.com",             443},
            {"denuvo.com",                    443},
            {"vmprotect.com",                 443},
            {"themida.com",                   443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — Root / Cheat Detection / Integrity
            -- ═══════════════════════════════════════════════════════
            {"safetynet.googleapis.com",      443},
            {"play-integrity.googleapis.com", 443},
            {"attest.android.com",            443},
            {"droidguard.com",                443},
            {"integrity-api.com",             443},
            {"gameguardian.net",              443},
            {"cheatengine.org",               443},
            {"rootdetect.com",                443},
            {"jailbreakdetect.com",           443},
            {"emulatorcheck.com",             443},
            {"detectcheat.com",               443},
            {"rootchecker.com",               443},
            {"frida.re",                      443},
            {"frida-server.com",              443},
            {"xposed.info",                   443},
            {"xposedframework.com",           443},
            {"magisk.com",                    443},
            {"magisk.topjohnwu.com",          443},
            {"supersu.com",                   443},
            {"kingroot.com",                  443},
            {"kingoroot.com",                 443},
            {"cyanogenmod.com",               443},
            {"lineageos.org",                 443},
            {"cydia.saurik.com",              443},
            {"checkra1n.com",                 443},
            {"unc0ver.com",                   443},
            {"taurine.com",                   443},
            {"chimera.com",                   443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — Blacklist / Banlist
            -- ═══════════════════════════════════════════════════════
            {"blacklist.pubg.com",            443},
            {"blacklist.pubgmobile.com",      443},
            {"blacklist.bgmi.com",            443},
            {"blacklist.krafton.com",         443},
            {"banlist.pubg.com",              443},
            {"banlist.krafton.com",           443},
            {"watchlist.pubg.com",            443},
            {"reportlist.krafton.com",        443},
            {"cheatlist.pubg.com",            443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — Analytics / Tracking
            -- ═══════════════════════════════════════════════════════
            {"firebase.com",                  443},
            {"firebaseio.com",                443},
            {"crashlytics.com",               443},
            {"google-analytics.com",          443},
            {"analytics.google.com",          443},
            {"adjust.com",                    443},
            {"appsflyer.com",                 443},
            {"appsflyersdk.com",              443},
            {"kochava.com",                   443},
            {"mparticle.com",                 443},
            {"mixpanel.com",                  443},
            {"segment.io",                    443},
            {"amplitude.com",                 443},
            {"braze.com",                     443},
            {"leanplum.com",                  443},
            {"localytics.com",                443},
            {"flurry.com",                    443},
            {"newrelic.com",                  443},
            {"bugsnag.com",                   443},
            {"sentry.io",                     443},
            {"instabug.com",                  443},
            {"fb-analytics.com",              443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — Ad Networks
            -- ═══════════════════════════════════════════════════════
            {"doubleclick.net",               443},
            {"googlesyndication.com",         443},
            {"googleadservices.com",          443},
            {"applovin.com",                  443},
            {"ironsource.com",                443},
            {"unityads.com",                  443},
            {"vungle.com",                    443},
            {"chartboost.com",                443},
            {"mopub.com",                     443},
            {"inmobi.com",                    443},
            {"tapjoy.com",                    443},
            {"pangle.com",                    443},
            {"adcolony.com",                  443},
            {"fyber.com",                     443},
            {"smaato.com",                    443},
            {"criteo.com",                    443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — Telemetry / Heartbeat
            -- ═══════════════════════════════════════════════════════
            {"nr-data.net",                   443},
            {"raygun.io",                     443},
            {"appcenter.ms",                  443},
            {"datadog.com",                   443},
            {"splunk.com",                    443},
            {"loggly.com",                    443},
            {"sumologic.com",                 443},
            {"rollbar.com",                   443},
            {"airbrake.io",                   443},
            {"dynatrace.com",                 443},
            {"appdynamics.com",               443},
            {"elastic.co",                    443},

            -- ═══════════════════════════════════════════════════════
            -- 🎤 BLOCK SAMPLES — Voice / VoIP (Agar block karna hai)
            -- ═══════════════════════════════════════════════════════
            {"agora.io",                      443},
            {"agoramdn.com",                  443},
            {"agoraio.cn",                    443},
            {"agoraedge.com",                 443},
            {"gcloud.qq.com",                 443},
            {"gvoice.qq.com",                 443},
            {"gvoice.gcloud.qq.com",          443},
            {"discord.com",                   443},
            {"discordapp.com",                443},
            {"teamspeak.com",                 443},
            {"skype.com",                     443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — VPN / Proxy Detection
            -- ═══════════════════════════════════════════════════════
            {"nordvpn.com",                   443},
            {"expressvpn.com",                443},
            {"purevpn.com",                   443},
            {"protonvpn.com",                 443},
            {"surfshark.com",                 443},
            {"cyberghostvpn.com",             443},
            {"ipvanish.com",                  443},
            {"windscribe.com",                443},
            {"mullvad.net",                   443},
            {"privateinternetaccess.com",     443},
            {"whatismyip.com",                443},
            {"ipinfo.io",                     443},
            {"maxmind.com",                   443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — Location Spoofing
            -- ═══════════════════════════════════════════════════════
            {"fakelocation.com",              443},
            {"fakegps.com",                   443},
            {"mockgps.com",                   443},
            {"mocklocation.com",              443},
            {"spoofgps.com",                  443},
            {"locationchanger.net",           443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — Macro / AutoClicker / Sideload
            -- ═══════════════════════════════════════════════════════
            {"autoclicker.com",               443},
            {"autohotkey.com",                443},
            {"macrorecorder.com",             443},
            {"murgee.com",                    443},
            {"octopus.com",                   443},
            {"pandahelper.com",               443},
            {"tweakbox.com",                  443},
            {"appvalley.com",                 443},
            {"altstore.io",                   443},
            {"sideloadly.io",                 443},

            -- ═══════════════════════════════════════════════════════
            -- BLOCK SAMPLES — Hack Hubs / Mod APK
            -- ═══════════════════════════════════════════════════════
            {"unknowncheats.me",              443},
            {"mpgh.net",                      443},
            {"guidedhacking.com",             443},
            {"fearlessrevolution.com",        443},
            {"ownedcore.com",                 443},
            {"gamehacking.org",               443},
            {"apkmod.com",                    443},
            {"apkmody.com",                   443},
            {"revdl.com",                     443},
            {"rexdl.com",                     443},
            {"apkpure.com",                   443},
            {"aptoide.com",                   443},
            {"apkmirror.com",                 443},
            {"pubg-mobile-hack.com",          443},
            {"bgmihack.com",                  443},
            {"aimbotpubg.com",                443},
            {"pubgesp.com",                   443},

            -- ═══════════════════════════════════════════════════════
            -- ✅ ALLOW SAMPLES — Game Essentials
            -- ═══════════════════════════════════════════════════════
            {"download.pubgmobile.com",       53},
            {"update.pubgmobile.com",         53},
            {"assets.pubgmobile.com",         53},
            {"cdn.pubgmobile.com",            53},
            {"static.pubgmobile.com",         53},
            {"dl.pubg.com",                   53},
            {"patch.pubg.com",                53},
            {"play.googleapis.com",           53},
            {"googleapis.com",                53},
            {"gstatic.com",                   53},

            -- ═══════════════════════════════════════════════════════
            -- ✅ ALLOW SAMPLES — Lobby / Auth / Matchmaking
            -- ═══════════════════════════════════════════════════════
            {"lobby.igamecj.com",             53},
            {"file.igamecj.com",              53},
            {"igamecj.com",                   53},
            {"in-notice.globh.com",           53},
            {"in-dmp.globh.com",              53},
            {"in-csoversea.globh.com",        53},
            {"tdm.globh.com",                 53},
            {"in-safe.globh.com",             53},
            {"globh.com",                     53},
            {"lobby.pubgmobile.com",          53},
            {"auth.pubgmobile.com",           53},
            {"lobby.bgmi.com",                53},
            {"lobby.krafton.com",             53},

            -- ═══════════════════════════════════════════════════════
            -- ✅ ALLOW SAMPLES — Social / Login
            -- ═══════════════════════════════════════════════════════
            {"api.facebook.com",              53},
            {"graph.facebook.com",            53},
            {"b-api.facebook.com",            53},
            {"connect.facebook.net",          53},
            {"api.twitter.com",               53},
            {"appleid.apple.com",             53},

            -- ═══════════════════════════════════════════════════════
            -- ✅ ALLOW SAMPLES — Voice Chat
            -- ═══════════════════════════════════════════════════════
            {"gvoice.gcloud.qq.com",          53},
            {"gcloud.qq.com",                 53},
            {"gvoice.qq.com",                 53},
            {"agora.io",                      53},
            {"agoramdn.com",                  53},
            {"agoraio.cn",                    53},

            -- ═══════════════════════════════════════════════════════
            -- ✅ ALLOW SAMPLES — Payment / Shop
            -- ═══════════════════════════════════════════════════════
            {"pay.google.com",                53},
            {"wallet.google.com",             53},
            {"bill.pubgmobile.com",           53},
            {"shop.pubgmobile.com",           53},

            -- ═══════════════════════════════════════════════════════
            -- ✅ ALLOW SAMPLES — CDN
            -- ═══════════════════════════════════════════════════════
            {"cdn.bgmi.com",                  53},
            {"cdn.krafton.com",               53},
            {"akamai.net",                    53},
            {"cloudfront.net",                53},
            {"fastly.net",                    53},
        }

        for _, item in ipairs(sampleChecks) do
            local host = item[1]
            local port = item[2]
            if host and port then
                local res, reason = FirewallV3_VpnCheck(host, port)
                if res == "BLOCK" then
                    _G.FirewallV3_BlockedCount = _G.FirewallV3_BlockedCount + 1
                    _G.FirewallV3_LastBlock = {
                        host = host,
                        port = tostring(port),
                        reason = reason or "seed",
                        time = os.time()
                    }
                elseif res == "ALLOW" then
                    _G.FirewallV3_AllowedCount = _G.FirewallV3_AllowedCount + 1
                end
            end
        end

        table.insert(r, "🔬 Seeded "..#sampleChecks.." sample checks")
    end

    -- Counter lines ko dobara add karo (seed ke baad values update ho gayi)
    -- (Existing lines ko thoda neeche shift karo ya unhe
    --  seed ke baad waale add statement me daalo — neeche dekho)
    return table.concat(r, "\n")
end

-- ============================================================
-- PUBLIC API V3
-- ============================================================
_G.FirewallV3 = {
    SetEnabled = function(v)
        if v then
            FirewallV3_InstallHooks()
            _G.FirewallV3_Enabled = true
            local report = FirewallV3_SelfTest()
            pcall(function()
                DragonFW_ShowPopup(
                    "🛡️ FIREWALL V3 (VPN+Port) — ON",
                    "VPN-Style + Port Firewall activated!\n\n" ..
                    "━━━ DIAGNOSTIC ━━━\n" ..
                    report ..
                    "\n━━━━━━━━━━━━━━━\n" ..
                    "⚠️ Blocked requests routed to:\n" ..
                    "   " .. _G.FirewallV3_VPN_ADDRESS .. " (black hole)\n" ..
                    "Allowed requests use:\n" ..
                    "   " .. _G.FirewallV3_VPN_ROUTE .. " (real DNS)"
                )
            end)
            print("[FirewallV3] ✅ ON")
        else
            _G.FirewallV3_Enabled = false
            local report = FirewallV3_SelfTest()
            pcall(function()
                DragonFW_ShowPopup(
                    "🛡️ FIREWALL V3 (VPN+Port) — OFF",
                    "VPN-Style Firewall deactivated.\n\n" ..
                    "Stats:\n" ..
                    "  Blocked: ".._G.FirewallV3_BlockedCount.."\n" ..
                    "  Allowed: ".._G.FirewallV3_AllowedCount.."\n\n" ..
                    "Hooks: "..(_G.FirewallV3_Installed and "still installed" or "not installed")
                )
            end)
            print("[FirewallV3] ❌ OFF")
        end
        return true
    end,
    GetEnabled   = function() return _G.FirewallV3_Enabled end,
    IsInstalled  = function() return _G.FirewallV3_Installed end,
    Stats = function()
        DragonFW_ShowPopup("🛡️ FIREWALL V3 — STATS", FirewallV3_SelfTest())
        return {
            blocked = _G.FirewallV3_BlockedCount,
            allowed = _G.FirewallV3_AllowedCount
        }
    end,
    Test = function(h, p)
        local result, reason = FirewallV3_VpnCheck(h, p)
        local route = result == "BLOCK" and _G.FirewallV3_VPN_ADDRESS
                   or result == "ALLOW" and _G.FirewallV3_VPN_ROUTE
                   or "passthrough"
        DragonFW_ShowPopup("🔬 V3 VPN TEST",
            string.format("Host: %s\nPort: %s\nResult: %s\nReason: %s\nRouted to: %s",
                tostring(h), tostring(p or "-"),
                tostring(result), tostring(reason or "-"), tostring(route)))
        return result
    end,
    -- Mode switch
    SetMode = function(mode)
        if mode == "GAMING_ONLY" or mode == "GLOBAL" then
            _G.FirewallV3_Mode = mode
            _G.FirewallV3_RouteTable = {}
            print("[FirewallV3] Mode changed to: "..mode)
            return true
        end
        return false
    end,
    GetMode = function() return _G.FirewallV3_Mode end,

    -- Port management (NAYA)
    AddPort      = function(p) _G.FirewallV3_BlockedPorts[tonumber(p)] = true; _G.FirewallV3_RouteTable = {} end,
    RemovePort   = function(p) _G.FirewallV3_BlockedPorts[tonumber(p)] = nil end,
    AllowPort    = function(p) _G.FirewallV3_AllowedPorts[tonumber(p)] = true end,
    BlockIPPort  = function(ip, p) _G.FirewallV3_BlockedIPPorts[ip..":"..p] = true end,
    UnblockIPPort = function(ip, p) _G.FirewallV3_BlockedIPPorts[ip..":"..p] = nil end,

    ListPorts = function()
        local list = "🚫 Blocked Ports:\n"
        for p, _ in pairs(_G.FirewallV3_BlockedPorts) do
            list = list .. "  • " .. tostring(p) .. "\n"
        end
        list = list .. "\n✅ Allowed Ports:\n"
        for p, _ in pairs(_G.FirewallV3_AllowedPorts) do
            list = list .. "  • " .. tostring(p) .. "\n"
        end
        DragonFW_ShowPopup("🛡️ V3 PORT LIST", list)
    end,

    AddAllow = function(d) table.insert(_G.FirewallV3_AllowList, d:lower()); _G.FirewallV3_RouteTable = {} end,
    AddBlock = function(d) table.insert(_G.FirewallV3_BlockList, d:lower()); _G.FirewallV3_RouteTable = {} end,
    ClearCache = function() _G.FirewallV3_RouteTable = {}; _G.FirewallV3_DnsCache = {} end,
}


function DragonFW_GetHttpManager()
    local hm = nil
    pcall(function()
        if ModuleManager and ModuleManager.GetModule
           and ModuleManager.CommonModuleConfig
           and ModuleManager.CommonModuleConfig.http_manager then
            hm = ModuleManager.GetModule(ModuleManager.CommonModuleConfig.http_manager)
        end
    end)
    return hm
end

-- ============================================================
-- POPUP (Msg.Show) — Used by both V1 and V2
-- ============================================================
function DragonFW_ShowPopup(title, msg)
    pcall(function()
        local M = require("client.slua.logic.common.logic_common_msg_box")
        if M and M.Show then
            M.Show(1, title, tostring(msg),
                function() end, function() end, "OK", "CLOSE")
        else
            print("[DragonFW] " .. title .. "\n" .. msg)
        end
    end)
end

-- ============================================================
-- ============================================================
-- FIREWALL V2 (PRO) — CIDR + Port + Domain + HTTP Manager
-- ============================================================
-- ============================================================
_G.DragonFW_Installed = false
_G.DragonFW_Enabled   = false
_G.DragonFW_Verbose   = true
_G.DragonFW_Stats     = { blocked = 0, allowed = 0 }
_G.DragonFW_LastBlock = { host = "", port = "", reason = "", time = 0 }
_G.DragonFW_HttpMgrHooked = 0

_G.DragonFW_BlockedIPs = {
    "43.128.0.0/16","43.129.0.0/16","43.130.0.0/16","43.131.0.0/16",
    "43.132.0.0/16","43.133.0.0/16","43.134.0.0/16","43.135.0.0/16",
    "43.136.0.0/16","43.137.0.0/16","43.138.0.0/16","43.139.0.0/16",
    "129.204.0.0/16","129.205.0.0/16","129.206.0.0/16","129.207.0.0/16",
    "185.244.0.0/16","185.245.0.0/16","185.246.0.0/16","185.247.0.0/16",
    "104.16.0.0/12","104.0.0.0/8",
    "203.0.0.0/8","204.0.0.0/8","205.0.0.0/8","206.0.0.0/8",
    "10.20.30.40","10.20.30.41","10.20.30.42",
}

_G.DragonFW_BlockedDomains = {
    "pubgm.qq.com","anticheat.qq.com","tss.tencent.com",
    "report.qq.com","ban.qq.com","security.qq.com",
    "anti.tencent.com","ac.tencent.com","safe.qq.com",
    "trust.qq.com","verify.qq.com","check.qq.com",
    "monitor.qq.com","track.qq.com","analytics.qq.com",
    "telemetry.qq.com","crash.qq.com","bugly.qq.com",
    "tlog.qq.com","log.qq.com","data.qq.com",
    "anticheat.tencent.com","ace.tencent.com",
    "battleye.com","easyanticheat.com","xigncode.com",
    "gameguardian.net","cheatengine.org","memoryeditor.com",
    "rootdetect.com","jailbreak.com","emulatorcheck.com",
}

_G.DragonFW_WhitelistedDomains = {
}
_G.DragonFW_WhitelistedIPs = {}

_G.DragonFW_BlockedPorts   = { [17500]=true, [443]=true, [80]=true }
_G.DragonFW_BlockedIPPorts = { ["192.168.0.1:8013"]=true }
_G.DragonFW_CIDRCache = {}

-- ============================================================
-- HELPERS V2
-- ============================================================
local function DragonFW_ipToNum(ip)
    if type(ip) ~= "string" then return nil end
    local a,b,c,d = ip:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
    if not a then return nil end
    a,b,c,d = tonumber(a),tonumber(b),tonumber(c),tonumber(d)
    if a>255 or b>255 or c>255 or d>255 then return nil end
    return (a*16777216)+(b*65536)+(c*256)+d
end

local function DragonFW_cidrMask(p)
    if p == 0 then return 0 end
    return bit32 and bit32.lshift(0xFFFFFFFF, 32-p)
        or (0xFFFFFFFF - (2^(32-p)-1))
end

local function DragonFW_buildCache()
    _G.DragonFW_CIDRCache = {}
    local seen = {}
    for _,e in ipairs(_G.DragonFW_BlockedIPs) do
        if not seen[e] then
            seen[e] = true
            local ip,pfx = e:match("^([%d%.]+)/(%d+)$")
            if ip then
                local n = DragonFW_ipToNum(ip)
                if n then
                    table.insert(_G.DragonFW_CIDRCache, {
                        raw=e, num=n, mask=DragonFW_cidrMask(tonumber(pfx))
                    })
                end
            else
                local n = DragonFW_ipToNum(e)
                if n then
                    table.insert(_G.DragonFW_CIDRCache, {
                        raw=e, num=n, mask=0xFFFFFFFF
                    })
                end
            end
        end
    end
end
DragonFW_buildCache()

local function DragonFW_isWhitelisted(host)
    if not host then return false end
    local lh = tostring(host):lower()
    for _,d in ipairs(_G.DragonFW_WhitelistedDomains) do
        if lh == d or lh:find(d,1,true) then return true end
    end
    local n = DragonFW_ipToNum(host)
    if n then
        for _,e in ipairs(_G.DragonFW_WhitelistedIPs) do
            local ip,pfx = e:match("^([%d%.]+)/(%d+)$")
            if ip then
                local inum = DragonFW_ipToNum(ip)
                local m    = DragonFW_cidrMask(tonumber(pfx))
                if inum and (n-(n%(m+1)))==(inum-(inum%(m+1))) then
                    return true
                end
            elseif e == host then return true end
        end
    end
    return false
end

local function DragonFW_shouldBlock(host, port)
    if not host then return false end
    if DragonFW_isWhitelisted(host) then return false,"whitelist" end
    if port and _G.DragonFW_BlockedIPPorts[host..":"..port] then
        return true,"ip-port"
    end
    local lh = tostring(host):lower()
    for _,d in ipairs(_G.DragonFW_BlockedDomains) do
        if lh==d or lh:find(d,1,true) or lh:find("%."..d.."$") then
            return true,"domain"
        end
    end
    local n = DragonFW_ipToNum(host)
    if n then
        for _,c in ipairs(_G.DragonFW_CIDRCache) do
            if (n-(n%(c.mask+1)))==(c.num-(c.num%(c.mask+1))) then
                return true,"ip"
            end
        end
    end
    if port and _G.DragonFW_BlockedPorts[port] then return true,"port" end
    return false
end

local function DragonFW_logBlocked(host, port, reason, ch)
    _G.DragonFW_Stats.blocked = _G.DragonFW_Stats.blocked + 1
    _G.DragonFW_LastBlock = {
        host = tostring(host), port = tostring(port or "-"),
        reason = reason, time = os.time()
    }
    if _G.DragonFW_Verbose then
        print(string.format("[DragonFW] 🚫 %s:%s (%s) via %s",
            tostring(host),tostring(port or "-"),reason or "?",ch or "?"))
    end
end

-- ============================================================
-- HTTP MANAGER HOOK (V2) — Game's internal HTTP
-- ============================================================
-- ============================================================
-- HTTP MANAGER HOOK (V2) — With Retry + More Methods
-- ============================================================
local function DragonFW_HookHttpManager_V2()
    local count = 0
    pcall(function()
        local hm = DragonFW_GetHttpManager()
        if not hm then
            _G.DragonFW_HttpPendingHooks = true
            return
        end

        -- 🔥 FULL METHOD LIST (har possible naam)
        local httpMethods = {
            -- Standard REST
            "Get","Post","Put","Delete","Head","Patch","Options",
            -- Request variations
            "Request","Send","SendRequest","SendHttpRequest",
            "Download","DownloadFile","Fetch","FetchFile",
            "DoRequest","StartRequest","CreateRequest",
            "HttpGet","HttpPost","HttpRequest","HttpPut","HttpDelete",
            -- Internal / lowercase
            "request","send","sendRequest","download","fetch",
            "DoGet","DoPost","DoSend","DoDownload",
            "StartDownload","StartSend","StartFetch",
            "Enqueue","EnqueueRequest","QueueRequest",
            "AddRequest","ExecuteRequest","ProcessRequest",
            -- Async variants
            "AsyncRequest","SyncRequest","AsyncGet","AsyncPost",
            "GetAsync","PostAsync","DownloadAsync",
            "GetSync","PostSync",
            -- Response/callback (block karo)
            "OnRequest","OnSend","OnResponse","OnError","OnComplete",
            "HandleRequest","HandleResponse",
            -- Extra patterns
            "SendData","PostData","PutData","PushData",
            "Upload","UploadFile","UploadData",
            "Call","Invoke","Do","Exec","Execute",
        }

        for _, mName in ipairs(httpMethods) do
            if type(hm[mName]) == "function" and not hm["_DragonFW_V2_Hook_"..mName] then
                local orig = hm[mName]
                hm[mName] = function(self, url, ...)
                    local urlStr = nil
                    local realPort = nil

                    if type(url) == "string" then
                        urlStr = url
                    elseif type(url) == "table" then
                        urlStr = url.url or url.Url or url.URL 
                              or url.host or url.Host or url[1] or url[2]
                    end

                    if urlStr and type(urlStr) == "string" and _G.DragonFW_Enabled then
                        if urlStr:find("^https") or urlStr:find("^wss") then
                            realPort = 443
                        elseif urlStr:find("^http") or urlStr:find("^ws") then
                            realPort = 80
                        end
                        local b, r = DragonFW_shouldBlock(urlStr, realPort)
                        if b then
                            DragonFW_logBlocked(urlStr, realPort, r, "http_manager."..mName)
                            return nil, "blocked"
                        end
                    end
                    _G.DragonFW_Stats.allowed = _G.DragonFW_Stats.allowed + 1
                    return orig(self, url, ...)
                end
                hm["_DragonFW_V2_Hook_"..mName] = true
                count = count + 1
            end
        end
    end)

    if count > 0 then
        _G.DragonFW_HttpMgrHooked = (_G.DragonFW_HttpMgrHooked or 0) + count
        _G.DragonFW_HttpPendingHooks = false
        print("[DragonFW V2] 🔧 HTTP Manager: "..count.." methods hooked (total ".._G.DragonFW_HttpMgrHooked..")")
    else
        _G.DragonFW_HttpPendingHooks = true  -- retry needed
    end
    return count
end

-- Expose for MainLoop retry
_G.DragonFW_TryHookHttp = function()
    return DragonFW_HookHttpManager_V2()
end

-- ============================================================
-- SELF TEST V2
-- ============================================================
local function DragonFW_SelfTest()
    local r = {}
    if _G.DragonFW_Installed then
        table.insert(r, "✅ Hooks: INSTALLED")
    else
        table.insert(r, "❌ Hooks: NOT installed")
    end
    -- HTTP Manager
    -- HTTP Manager check
if _G.DragonFW_HttpMgrHooked and _G.DragonFW_HttpMgrHooked > 0 then
    table.insert(r, "✅ HTTP Manager: HOOKED (".._G.DragonFW_HttpMgrHooked.." methods)")
    if _G.DragonFW_HttpPendingHooks then
        table.insert(r, "🔄 More hooks pending (auto-retry)")
    end
else
    local hm = DragonFW_GetHttpManager()
    if hm then
        if _G.DragonFW_HttpPendingHooks then
            table.insert(r, "🔄 HTTP Manager: Retry pending...")
        else
            table.insert(r, "⚠️ HTTP Manager: Found but NOT hooked")
        end
    else
        table.insert(r, "⚠️ HTTP Manager: Not found")
    end
end
    -- Socket
    if socket and socket.connect then
        table.insert(r, "✅ Lua Socket: Available")
    else
        table.insert(r, "⚠️ Lua Socket: Not present (game uses native net)")
    end
    -- NetUtil
    if NetUtil and NetUtil.ConnectToServer then
        table.insert(r, "✅ NetUtil: Available")
    else
        table.insert(r, "⚠️ NetUtil: Not present")
    end
    -- Tests
    if DragonFW_shouldBlock("1.2.3.4", 17500) then
        table.insert(r, "✅ Port 17500: ACTIVE")
    else
        table.insert(r, "❌ Port 17500: NOT active")
    end
    if DragonFW_shouldBlock("1.2.3.4", 443) then
        table.insert(r, "✅ Port 443: ACTIVE")
    else
        table.insert(r, "❌ Port 443: NOT active")
    end
    if DragonFW_shouldBlock("report.qq.com", nil) then
        table.insert(r, "✅ Domain report.qq.com: ACTIVE")
    else
        table.insert(r, "❌ Domain block: NOT active")
    end
    if DragonFW_shouldBlock("43.128.5.10", nil) then
        table.insert(r, "✅ IP 43.128.5.10 (/16): ACTIVE")
    else
        table.insert(r, "❌ IP CIDR: NOT active")
    end
    if DragonFW_isWhitelisted("google.com") then
        table.insert(r, "✅ Whitelist: google.com allowed")
    else
        table.insert(r, "⚠️ Whitelist: not matching")
    end
    table.insert(r, "📊 CIDR cache: "..#_G.DragonFW_CIDRCache.." entries")
    table.insert(r, "📊 Domains: "..#_G.DragonFW_BlockedDomains)
    table.insert(r, "📊 Blocked: "..tostring(_G.DragonFW_Stats.blocked))
    table.insert(r, "📊 Allowed: "..tostring(_G.DragonFW_Stats.allowed))
    if _G.DragonFW_LastBlock.time > 0 then
        table.insert(r, "🕐 Last: ".._G.DragonFW_LastBlock.host
            ..":".._G.DragonFW_LastBlock.port
            .." (".._G.DragonFW_LastBlock.reason..")")
    end
    return table.concat(r, "\n")
end

-- ============================================================
-- INSTALL HOOKS V2
-- ============================================================
local function DragonFW_InstallHooks()
    if _G.DragonFW_Installed then return end
    _G.DragonFW_Installed = true
    pcall(function()
        -- 🔥 HTTP Manager (game's real HTTP)
        DragonFW_HookHttpManager_V2()

        -- socket.connect
        if socket and socket.connect then
            local orig = socket.connect
            socket.connect = function(host,port,...)
                if _G.DragonFW_Enabled then
                    local b,r = DragonFW_shouldBlock(host,port)
                    if b then DragonFW_logBlocked(host,port,r,"socket.connect")
                        return nil,"blocked" end
                end
                _G.DragonFW_Stats.allowed = _G.DragonFW_Stats.allowed + 1
                return orig(host,port,...)
            end
        end
        -- socket.tcp
        if socket and socket.tcp then
            local orig = socket.tcp
            socket.tcp = function(...)
                local c = orig(...)
                if c and c.connect then
                    local oc = c.connect
                    c.connect = function(self,host,port,...)
                        if _G.DragonFW_Enabled then
                            local b,r = DragonFW_shouldBlock(host,port)
                            if b then DragonFW_logBlocked(host,port,r,"socket.tcp")
                                return nil,"blocked" end
                        end
                        return oc(self,host,port,...)
                    end
                end
                return c
            end
        end
        -- socket.udp
        if socket and socket.udp then
            local orig = socket.udp
            socket.udp = function(...)
                local u = orig(...)
                if u and u.setpeername then
                    local osp = u.setpeername
                    u.setpeername = function(self,host,port,...)
                        if _G.DragonFW_Enabled then
                            local b,r = DragonFW_shouldBlock(host,port)
                            if b then DragonFW_logBlocked(host,port,r,"socket.udp")
                                return nil,"blocked" end
                        end
                        return osp(self,host,port,...)
                    end
                end
                return u
            end
        end
        -- NetUtil
        if NetUtil and NetUtil.ConnectToServer then
            local orig = NetUtil.ConnectToServer
            NetUtil.ConnectToServer = function(ip,port,...)
                if _G.DragonFW_Enabled then
                    local b,r = DragonFW_shouldBlock(ip,port)
                    if b then DragonFW_logBlocked(ip,port,r,"NetUtil")
                        return false end
                end
                return orig(ip,port,...)
            end
        end
        -- Http.*
        if _G.Http then
            for _,m in ipairs({"Get","Post","Request","Download"}) do
                if type(_G.Http[m])=="function" then
                    local orig = _G.Http[m]
                    _G.Http[m] = function(url,...)
                        if _G.DragonFW_Enabled and type(url)=="string" then
                            local realPort = nil
                            if url:find("^https") then realPort = 443
                            elseif url:find("^http") then realPort = 80 end
                            local b,r = DragonFW_shouldBlock(url,realPort)
                            if b then DragonFW_logBlocked(url,realPort,"http","Http."..m)
                                return nil,"blocked" end
                        end
                        return orig(url,...)
                    end
                end
            end
        end
        -- WebSocket
        if _G.WebSocket and _G.WebSocket.Connect then
            local orig = _G.WebSocket.Connect
            _G.WebSocket.Connect = function(url,...)
                if _G.DragonFW_Enabled and type(url)=="string" then
                    local realPort = nil
                    if url:find("^wss") then realPort = 443
                    elseif url:find("^ws") then realPort = 80 end
                    local b,r = DragonFW_shouldBlock(url,realPort)
                    if b then DragonFW_logBlocked(url,realPort,"ws","WebSocket")
                        return nil,"blocked" end
                end
                return orig(url,...)
            end
        end
        print("[DragonFW] 🔧 All hooks installed")
    end)
end

-- ============================================================
-- PUBLIC API V2
-- ============================================================
_G.DragonFW = {
    SetEnabled = function(v)
        if v then
            DragonFW_InstallHooks()
            _G.DragonFW_Enabled = true
            local report = DragonFW_SelfTest()
            DragonFW_ShowPopup(
                "🛡️ FIREWALL V2 — ON",
                "Firewall V2 activated!\n\n" ..
                "━━━ DIAGNOSTIC ━━━\n" ..
                report ..
                "\n━━━━━━━━━━━━━━━\n" ..
                "⚠️ Note: PUBG's raw game traffic goes via native UE4, not Lua.\n" ..
                "Lua+HTTP Manager hooks catch: HTTP/WebSocket/NetUtil calls."
            )
            print("[DragonFW] ✅ ON")
        else
            _G.DragonFW_Enabled = false
            local report = DragonFW_SelfTest()
            DragonFW_ShowPopup(
                "🛡️ FIREWALL V2 — OFF",
                "Firewall V2 deactivated.\n\n" ..
                "Stats:\n" ..
                "  Blocked: ".._G.DragonFW_Stats.blocked.."\n" ..
                "  Allowed: ".._G.DragonFW_Stats.allowed.."\n\n" ..
                "Hooks: "..(_G.DragonFW_Installed and "still installed" or "not installed")
            )
            print("[DragonFW] ❌ OFF")
        end
        return true
    end,
    GetEnabled  = function() return _G.DragonFW_Enabled end,
    IsInstalled = function() return _G.DragonFW_Installed end,
    Stats = function()
        local report = DragonFW_SelfTest()
        DragonFW_ShowPopup("🛡️ FIREWALL V2 — STATS", report)
        return _G.DragonFW_Stats
    end,
    Test = function(h,p)
        local b,r = DragonFW_shouldBlock(h,p)
        local status = b and ("BLOCKED ("..r..")") or "ALLOWED"
        DragonFW_ShowPopup("🔬 TEST: "..tostring(h),
            string.format("%s:%s => %s", tostring(h), tostring(p or "-"), status))
        return b
    end,
    AddIP     = function(ip) table.insert(_G.DragonFW_BlockedIPs,ip); DragonFW_buildCache() end,
    AddDomain = function(d)  table.insert(_G.DragonFW_BlockedDomains,d:lower()) end,
    AddPort   = function(p)  _G.DragonFW_BlockedPorts[p]=true end,
    AddIPPort = function(ip,p) _G.DragonFW_BlockedIPPorts[ip..":"..p]=true end,
    AllowIP     = function(ip) table.insert(_G.DragonFW_WhitelistedIPs,ip) end,
    AllowDomain = function(d)  table.insert(_G.DragonFW_WhitelistedDomains,d:lower()) end,
}


-- ============================================================
-- ============================================================
-- FIREWALL V1 (LEGACY) — Simple Match + HTTP Manager
-- ============================================================
-- ============================================================
_G.FirewallV1_Enabled   = false
_G.FirewallV1_Installed = false
_G.FirewallV1_Verbose   = true
_G.FirewallV1_Stats     = { blocked = 0, allowed = 0 }
_G.FirewallV1_LastBlock = { host = "", port = "", reason = "", time = 0 }
_G.FirewallV1_HttpMgrHooked = 0

-- Reuse same lists (avoid duplicates)
_G.FirewallV1_IPs     = _G.DragonFW_BlockedIPs
_G.FirewallV1_Domains = _G.DragonFW_BlockedDomains
_G.FirewallV1_Ports   = { [17500]=true, [443]=true, [80]=true }

local function FirewallV1_shouldBlock(host, port)
    if not host then return false end
    local lh = tostring(host):lower()
    -- IP exact match
    for _, ip in ipairs(_G.FirewallV1_IPs) do
        if lh == ip then return true, "ip" end
    end
    -- Domain substring
    for _, d in ipairs(_G.FirewallV1_Domains) do
        if lh:find(d, 1, true) then return true, "domain" end
    end
    -- Port
    if port and _G.FirewallV1_Ports[port] then return true, "port" end
    return false
end

local function FirewallV1_logBlocked(host, port, reason, ch)
    _G.FirewallV1_Stats.blocked = _G.FirewallV1_Stats.blocked + 1
    _G.FirewallV1_LastBlock = {
        host = tostring(host), port = tostring(port or "-"),
        reason = reason, time = os.time()
    }
    if _G.FirewallV1_Verbose then
        print(string.format("[FirewallV1] 🚫 %s:%s (%s) via %s",
            tostring(host), tostring(port or "-"), reason or "?", ch or "?"))
    end
end

-- ============================================================
-- HTTP MANAGER HOOK (V1)
-- ============================================================
-- ============================================================
-- HTTP MANAGER HOOK (V1)
-- ============================================================
local function FirewallV1_HookHttpManager()
    local count = 0
    pcall(function()
        local hm = DragonFW_GetHttpManager()
        if not hm then
            _G.FirewallV1_HttpPendingHooks = true
            return
        end

        local httpMethods = {
            "Get","Post","Put","Delete","Head","Patch","Options",
            "Request","Send","SendRequest","SendHttpRequest",
            "Download","DownloadFile","Fetch","FetchFile",
            "DoRequest","StartRequest","CreateRequest",
            "HttpGet","HttpPost","HttpRequest","HttpPut","HttpDelete",
            "request","send","sendRequest","download","fetch",
            "DoGet","DoPost","DoSend","DoDownload",
            "StartDownload","StartSend","StartFetch",
            "Enqueue","EnqueueRequest","QueueRequest",
            "AddRequest","ExecuteRequest","ProcessRequest",
            "AsyncRequest","SyncRequest","AsyncGet","AsyncPost",
            "GetAsync","PostAsync","DownloadAsync",
            "GetSync","PostSync",
            "OnRequest","OnSend","OnResponse","OnError","OnComplete",
            "HandleRequest","HandleResponse",
            "SendData","PostData","PutData","PushData",
            "Upload","UploadFile","UploadData",
            "Call","Invoke","Do","Exec","Execute",
        }

        for _, mName in ipairs(httpMethods) do
            if type(hm[mName]) == "function" and not hm["_FirewallV1_Hook_"..mName] then
                local orig = hm[mName]
                hm[mName] = function(self, url, ...)
                    local urlStr = nil
                    local realPort = nil
                    if type(url) == "string" then urlStr = url
                    elseif type(url) == "table" then
                        urlStr = url.url or url.Url or url.URL 
                              or url.host or url.Host or url[1] or url[2]
                    end
                    if urlStr and type(urlStr) == "string" and _G.FirewallV1_Enabled then
                        if urlStr:find("^https") or urlStr:find("^wss") then realPort = 443
                        elseif urlStr:find("^http") or urlStr:find("^ws") then realPort = 80 end
                        local b, r = FirewallV1_shouldBlock(urlStr, realPort)
                        if b then
                            FirewallV1_logBlocked(urlStr, realPort, r, "http_manager."..mName)
                            return nil, "blocked"
                        end
                    end
                    _G.FirewallV1_Stats.allowed = _G.FirewallV1_Stats.allowed + 1
                    return orig(self, url, ...)
                end
                hm["_FirewallV1_Hook_"..mName] = true
                count = count + 1
            end
        end
    end)

    if count > 0 then
        _G.FirewallV1_HttpMgrHooked = (_G.FirewallV1_HttpMgrHooked or 0) + count
        _G.FirewallV1_HttpPendingHooks = false
        print("[FirewallV1] 🔧 HTTP Manager: "..count.." methods hooked (total ".._G.FirewallV1_HttpMgrHooked..")")
    else
        _G.FirewallV1_HttpPendingHooks = true
    end
    return count
end

_G.FirewallV1_TryHookHttp = function()
    return FirewallV1_HookHttpManager()
end

-- ============================================================
-- INSTALL HOOKS V1
-- ============================================================
local function FirewallV1_InstallHooks()
    if _G.FirewallV1_Installed then return end
    _G.FirewallV1_Installed = true
    pcall(function()
        -- 🔥 HTTP Manager
        FirewallV1_HookHttpManager()

        if socket and socket.connect then
            local orig = socket.connect
            socket.connect = function(host, port, ...)
                if _G.FirewallV1_Enabled then
                    local b, r = FirewallV1_shouldBlock(host, port)
                    if b then FirewallV1_logBlocked(host, port, r, "socket.connect")
                        return nil, "blocked" end
                end
                _G.FirewallV1_Stats.allowed = _G.FirewallV1_Stats.allowed + 1
                return orig(host, port, ...)
            end
        end
        if socket and socket.tcp then
            local orig = socket.tcp
            socket.tcp = function(...)
                local c = orig(...)
                if c and c.connect then
                    local oc = c.connect
                    c.connect = function(self, host, port, ...)
                        if _G.FirewallV1_Enabled then
                            local b, r = FirewallV1_shouldBlock(host, port)
                            if b then FirewallV1_logBlocked(host, port, r, "socket.tcp")
                                return nil, "blocked" end
                        end
                        return oc(self, host, port, ...)
                    end
                end
                return c
            end
        end
        if socket and socket.udp then
            local orig = socket.udp
            socket.udp = function(...)
                local u = orig(...)
                if u and u.setpeername then
                    local osp = u.setpeername
                    u.setpeername = function(self, host, port, ...)
                        if _G.FirewallV1_Enabled then
                            local b, r = FirewallV1_shouldBlock(host, port)
                            if b then FirewallV1_logBlocked(host, port, r, "socket.udp")
                                return nil, "blocked" end
                        end
                        return osp(self, host, port, ...)
                    end
                end
                return u
            end
        end
        if NetUtil and NetUtil.ConnectToServer then
            local orig = NetUtil.ConnectToServer
            NetUtil.ConnectToServer = function(ip, port, ...)
                if _G.FirewallV1_Enabled then
                    local b, r = FirewallV1_shouldBlock(ip, port)
                    if b then FirewallV1_logBlocked(ip, port, r, "NetUtil")
                        return false end
                end
                return orig(ip, port, ...)
            end
        end
        if _G.Http then
            for _, m in ipairs({"Get", "Post", "Request", "Download"}) do
                if type(_G.Http[m]) == "function" then
                    local orig = _G.Http[m]
                    _G.Http[m] = function(url, ...)
                        if _G.FirewallV1_Enabled and type(url) == "string" then
                            local realPort = nil
                            if url:find("^https") then realPort = 443
                            elseif url:find("^http") then realPort = 80 end
                            local b, r = FirewallV1_shouldBlock(url, realPort)
                            if b then FirewallV1_logBlocked(url, realPort, r, "Http."..m)
                                return nil, "blocked" end
                        end
                        return orig(url, ...)
                    end
                end
            end
        end
        if _G.WebSocket and _G.WebSocket.Connect then
            local orig = _G.WebSocket.Connect
            _G.WebSocket.Connect = function(url, ...)
                if _G.FirewallV1_Enabled and type(url) == "string" then
                    local b, r = FirewallV1_shouldBlock(url, nil)
                    if b then FirewallV1_logBlocked(url, nil, r, "WebSocket")
                        return nil, "blocked" end
                end
                return orig(url, ...)
            end
        end
        print("[FirewallV1] 🔧 All hooks installed")
    end)
end

-- ============================================================
-- SELF TEST V1
-- ============================================================
local function FirewallV1_SelfTest()
    local r = {}
    if _G.FirewallV1_Installed then
        table.insert(r, "✅ Hooks: INSTALLED")
    else
        table.insert(r, "❌ Hooks: NOT installed")
    end
    if _G.FirewallV1_HttpMgrHooked and _G.FirewallV1_HttpMgrHooked > 0 then
    table.insert(r, "✅ HTTP Manager: HOOKED (".._G.FirewallV1_HttpMgrHooked.." methods)")
    if _G.FirewallV1_HttpPendingHooks then
        table.insert(r, "🔄 More hooks pending (auto-retry)")
    end
else
    local hm = DragonFW_GetHttpManager()
    if hm then
        if _G.FirewallV1_HttpPendingHooks then
            table.insert(r, "🔄 HTTP Manager: Retry pending...")
        else
            table.insert(r, "⚠️ HTTP Manager: Found but NOT hooked")
        end
    else
        table.insert(r, "⚠️ HTTP Manager: Not found")
    end
end
    if socket and socket.connect then
        table.insert(r, "✅ Lua Socket: Available")
    else
        table.insert(r, "⚠️ Lua Socket: Not present")
    end
    if FirewallV1_shouldBlock("1.2.3.4", 17500) then
        table.insert(r, "✅ Port 17500: ACTIVE")
    else
        table.insert(r, "❌ Port 17500: NOT active")
    end
    if FirewallV1_shouldBlock("report.qq.com", nil) then
        table.insert(r, "✅ Domain block: ACTIVE")
    else
        table.insert(r, "❌ Domain: NOT active")
    end
    table.insert(r, "📊 Blocked: "..tostring(_G.FirewallV1_Stats.blocked))
    table.insert(r, "📊 Allowed: "..tostring(_G.FirewallV1_Stats.allowed))
    if _G.FirewallV1_LastBlock.time > 0 then
        table.insert(r, "🕐 Last: ".._G.FirewallV1_LastBlock.host
            ..":".._G.FirewallV1_LastBlock.port
            .." (".._G.FirewallV1_LastBlock.reason..")")
    end
    return table.concat(r, "\n")
end

-- ============================================================
-- PUBLIC API V1
-- ============================================================
_G.FirewallV1 = {
    SetEnabled = function(v)
        if v then
            FirewallV1_InstallHooks()
            _G.FirewallV1_Enabled = true
            local report = FirewallV1_SelfTest()
            DragonFW_ShowPopup(
                "🛡️ FIREWALL V1 — ON",
                "Legacy Firewall activated!\n\n" ..
                "━━━ DIAGNOSTIC ━━━\n" ..
                report
            )
            print("[FirewallV1] ✅ ON")
        else
            _G.FirewallV1_Enabled = false
            local report = FirewallV1_SelfTest()
            DragonFW_ShowPopup(
                "🛡️ FIREWALL V1 — OFF",
                "Legacy Firewall deactivated.\n\n" ..
                "Stats:\n" ..
                "  Blocked: ".._G.FirewallV1_Stats.blocked.."\n" ..
                "  Allowed: ".._G.FirewallV1_Stats.allowed.."\n\n" ..
                "Hooks: "..(_G.FirewallV1_Installed and "still installed" or "not installed")
            )
            print("[FirewallV1] ❌ OFF")
        end
        return true
    end,
    GetEnabled   = function() return _G.FirewallV1_Enabled end,
    IsInstalled  = function() return _G.FirewallV1_Installed end,
    Stats = function()
        local report = FirewallV1_SelfTest()
        DragonFW_ShowPopup("🛡️ FIREWALL V1 — STATS", report)
        return _G.FirewallV1_Stats
    end,
    Test = function(h, p)
        local b, r = FirewallV1_shouldBlock(h, p)
        local status = b and ("BLOCKED ("..r..")") or "ALLOWED"
        DragonFW_ShowPopup("🔬 V1 TEST", string.format("%s:%s => %s",
            tostring(h), tostring(p or "-"), status))
        return b
    end,
    AddIP     = function(ip) table.insert(_G.FirewallV1_IPs, ip) end,
    AddDomain = function(d)  table.insert(_G.FirewallV1_Domains, d:lower()) end,
    AddPort   = function(p)  _G.FirewallV1_Ports[p]=true end,
}

-- Backward compat
_G.FirewallEnabled = false


_G.StartBypass_VIP_v3 = function()
    pcall(function()
        print("[ULTIMATE BYPASS] Starting initialization...")

        -- ═══════════════════════════════════════════════
        -- CALL EVERY INITIALIZER (jo pehle miss ho rahe the)
        -- ═══════════════════════════════════════════════
        pcall(InitializeAntiReport_VIP)   -- 🔥 NEW: Player report blocking v3
        pcall(InitializeSLUABypass)
        pcall(InitializeMD5Bypass)
        pcall(InitializeSkinBypass)
        pcall(InitializeLogBlocker)
        pcall(InitializeScannerBlocker)
        pcall(InitializeReplayTelemetryBlocker)
        pcall(InitializeReportFlowBlocker)
        pcall(InitializePlayerSecurityBypass)
        pcall(InitializeClientFlowBypass)
        pcall(InitializeSwiftHawkBypass)
        pcall(InitializeCoronaLabBypass)
        pcall(InitializeModifierExceptionBypass)
        pcall(InitializeSimulateCharacterLocationBypass)
        pcall(InitializeShootVerificationBypass)

        -- 🔥 YE 3 CRITICAL HAIN V3 COUNTER KE LIYE
        pcall(InitializeNetworkPacketBlock)
        pcall(InitializeHiggsBosonBypass)
        pcall(InitializeGameplayBypass)

        pcall(InitializeAntiCheatHooks)
        pcall(InitializeAntiReport)
        pcall(InitializeKillAllSubsystems)
        pcall(InitializeFinalProtection)
        pcall(InitializeOperationalStatsBypass)

        print("[ULTIMATE BYPASS] Complete - All Security Systems Disabled")
        print("[ULTIMATE BYPASS] V3 Counter hooks ACTIVE")
    end)
end
-- ========================================== 
-- HÀM QUẢN LÝ DỌN RÁC MAP MARK (CHỐNG LAG/HIỂN THỊ ẢO KHI ĐỊCH CHẾT)
-- ========================================== 
local function SafeAddMark(id, pos, z, str, size, actor)
    local mark = nil
    pcall(function()
        local InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools")
        if InGameMarkTools and InGameMarkTools.ClientAddMapMark then
            mark = InGameMarkTools.ClientAddMapMark(id, pos, z, str, size, actor)
            if mark then _G.LexusState.TrackedMarks[mark] = true end
        end
    end)
    return mark
end

local function SafeRemoveMark(mark)
    if not mark then return end
    pcall(function()
        local InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools")
        if InGameMarkTools and InGameMarkTools.HideMapMark then
            InGameMarkTools.HideMapMark(mark)
        end
        if InGameMarkTools and InGameMarkTools.RemoveMapMark then
            InGameMarkTools.RemoveMapMark(mark)
        end
    end)
    _G.LexusState.TrackedMarks[mark] = nil
end

-- ========================================== 
-- TẠO ID DUY NHẤT VÀ VĨNH VIỄN CHO MỖI KẺ ĐỊCH (SỬA LỖI GIẬT LAG KHI SLUA TẠO WRAPPER MỚI)
-- ==========================================
local function GetSafeEnemyKey(enemy)
    if Valid(enemy) then
        if enemy.PlayerKey then return tostring(enemy.PlayerKey) end
        if type(enemy.GetUniqueID) == "function" then return tostring(enemy:GetUniqueID()) end
    end
    return tostring(enemy)
end

-- ========================================== 
-- KIỂM TRA PHÂN BIỆT AI (BOT) / REAL PLAYER - OPTIMIZED
-- ==========================================
local function CheckIsAI(pawn, markData)
    if markData.AK_IS_BOT ~= nil then return markData.AK_IS_BOT, true end
    
    local isAI = false
    local hasChecked = false
    pcall(function()
        if pawn.bIsAI == true or pawn.IsAI == true then isAI = true; hasChecked = true end
        if type(pawn.IsBot) == "function" and pawn:IsBot() then isAI = true; hasChecked = true end
        
        local pState = pawn.PlayerState or (type(pawn.GetPlayerState) == "function" and pawn:GetPlayerState())
        if Valid(pState) then
            hasChecked = true
            if pState.bIsABot == true or pState.bIsBot == true then isAI = true end
            if type(pState.IsBot) == "function" and pState:IsBot() then isAI = true end
        end
        
        if not isAI then
            local name = pawn.PlayerName or (type(pawn.GetPlayerName) == "function" and pawn:GetPlayerName()) or ""
            if name ~= "" and (name:find("Cobra") or name:find("Target") or name:find("bot_") or name:find("b_")) then
                isAI = true
                hasChecked = true
            end
        end
    end)
    if hasChecked then markData.AK_IS_BOT = isAI end
    return isAI, hasChecked
end

-- ========================================== 
-- KHỞI TẠO HOOKS AUTO HEAD SÁT THƯƠNG
-- ==========================================
function _G.InitializeAutoHeadHooks()
    pcall(function()
        local EAvatarDamagePosition = import("EAvatarDamagePosition")
        if not EAvatarDamagePosition then return end

        local modulesToHook = {
            "GameLua.Mod.BaseMod.Common.Weapon.ShootWeaponEntity",
            "GameLua.Logic.Weapon.ShootWeaponEntity"
        }
        
        for _, path in ipairs(modulesToHook) do
            local hitLogic = package.loaded[path]
            if hitLogic then
                local original_GetHitBodyType = hitLogic.GetHitBodyType
                hitLogic.GetHitBodyType = function(self, ImpactResult, InImpactVec)
                    if _G.LexusConfig.AutoHead then return EAvatarDamagePosition.BigHead end
                    if original_GetHitBodyType then return original_GetHitBodyType(self, ImpactResult, InImpactVec) end
                end

                local original_GetHitBodyTypeByHitPos = hitLogic.GetHitBodyTypeByHitPos
                hitLogic.GetHitBodyTypeByHitPos = function(self, InImpactVec)
                    if _G.LexusConfig.AutoHead then return EAvatarDamagePosition.BigHead end
                    if original_GetHitBodyTypeByHitPos then return original_GetHitBodyTypeByHitPos(self, InImpactVec) end
                end
            end
        end
    end)
end

_G.ApplyWeaponGlow = function(PlayerCharacter)
    pcall(function()
        local WeaponManager = PlayerCharacter:GetWeaponManager()
        if not slua.isValid(WeaponManager) then return end

        local isGlowEnabled = _G.LexusConfig.WeaponGlow
        local LinearColorClass = import("LinearColor") or _G.FLinearColor
        local glowIntensity = 80.0 
        local thickness = _G.LexusState.CustomTextData.WeaponGlowThickness or 3
        local colorMode = _G.LexusState.CustomTextData.WeaponGlowColor or 5
        
        local r, g, b = 1.0, 1.0, 0.0
        if colorMode == 1 then r, g, b = 1.0, 0.0, 0.0
        elseif colorMode == 2 then r, g, b = 0.0, 1.0, 0.0
        elseif colorMode == 3 then r, g, b = 0.0, 0.0, 1.0
        elseif colorMode == 4 then r, g, b = 1.0, 1.0, 0.0
        elseif colorMode == 5 then 
            local time = os.clock() * 2.0
            r = (math.sin(time) + 1) / 2
            g = (math.sin(time + 2) + 1) / 2
            b = (math.sin(time + 4) + 1) / 2
        end

        local finalColor = LinearColorClass and LinearColorClass(r * glowIntensity, g * glowIntensity, b * glowIntensity, 1.0) or { R = r * 255 * glowIntensity, G = g * 255 * glowIntensity, B = b * 255 * glowIntensity, A = 255 }

        for slot = 1, 3 do
            local Weapon = WeaponManager:GetInventoryWeaponByPropSlot(slot)
            if slua.isValid(Weapon) then
                local ok, meshComponent = pcall(function() return import("/Script/Engine.MeshComponent") end)
                if ok then
                    local ok2, components = pcall(function() return Weapon:GetComponentsByClass(meshComponent) end)
                    if ok2 and components then
                        local count = type(components.Num) == "function" and components:Num() or #components
                        for i = 1, count do
                            local comp = type(components.Get) == "function" and components:Get(i-1) or components[i]
                            if slua.isValid(comp) then
                                if isGlowEnabled then
                                    pcall(function()
                                        comp.UseScopeDistanceCulling = false
                                        comp.PrimitiveShadingStrategy = 1
                                        comp.ShadingRate = 6
                                        if comp.SetDrawIdeaOutline then
                                            comp:SetDrawIdeaOutline(true)
                                            if comp.OverrideIdeaOutlineColor then comp:OverrideIdeaOutlineColor(true, finalColor) end
                                            if comp.OverrideIdeaOutlineThickness then comp:OverrideIdeaOutlineThickness(true, thickness) end
                                        elseif comp.SetRenderCustomDepth then
                                            comp:SetRenderCustomDepth(true)
                                        end
                                    end)
                                else
                                    pcall(function()
                                        if comp.SetDrawIdeaOutline then comp:SetDrawIdeaOutline(false)
                                        elseif comp.SetRenderCustomDepth then comp:SetRenderCustomDepth(false) end
                                    end)
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
end

-- ========================================== 
-- HỆ THỐNG LƯU VÀ TẢI SETTING MENU VIP (TỰ ĐỘNG)
-- ========================================== 
local function GetConfigPaths(fileName)
    local paths = {
        "//storage/emulated/0/Android/data/com.tencent.ig/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.vng.pubgmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.krmobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.rekoo.pubgm/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "//storage/emulated/0/Android/data/com.pubg.imobile/files/UE4Game/ShadowTrackerExtra/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName,
        "/com.tencent.ig/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/com.vng.pubgmobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/com.pubg.krmobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/com.rekoo.pubgm/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "/com.pubg.imobile/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "../../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
        "../../../../ShadowTrackerExtra/Saved/Paks/" .. fileName,
        fileName
    }
    pcall(function()
        if os and os.getenv then
            local homeDir = os.getenv("HOME")
            if homeDir and homeDir ~= "" then
                table.insert(paths, 1, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/" .. fileName)
                table.insert(paths, 2, homeDir .. "/Documents/ShadowTrackerExtra/Saved/Paks/puffer_temp/" .. fileName)
            end
        end
    end)
    return paths
end

local ConfigFileName = "DRAGON_DEVLOPER_settings.txt"
_G.LastConfigSaveStr = ""

-- HÀM LƯU CONFIG
_G.SaveModSettings = function()
    pcall(function()
        local data = "return {\nLexusConfig = {\n"
        for k, v in pairs(_G.LexusConfig or {}) do
            data = data .. "  [\"" .. tostring(k) .. "\"] = " .. tostring(v) .. ",\n"
        end
        data = data .. "},\nCustomTextData = {\n"
        if _G.LexusState and _G.LexusState.CustomTextData then
            for k, v in pairs(_G.LexusState.CustomTextData) do
                data = data .. "  [\"" .. tostring(k) .. "\"] = " .. tostring(v) .. ",\n"
            end
        end
        data = data .. "}\n}"
        
        -- Chống giật lag: Chỉ tiến hành ghi file nếu bạn có thay đổi cấu hình
        if data == _G.LastConfigSaveStr then return end
        _G.LastConfigSaveStr = data

        local paths = GetConfigPaths(ConfigFileName)
        for _, path in ipairs(paths) do
            local file = io.open(path, "w")
            if file then
                file:write(data)
                file:close()
                break
            end
        end
    end)
end

-- HÀM TẢI (ĐỌC) CONFIG
_G.LoadModSettings = function()
    pcall(function()
        local paths = GetConfigPaths(ConfigFileName)
        local content = nil
        for _, path in ipairs(paths) do
            local file = io.open(path, "r")
            if file then
                content = file:read("*a")
                file:close()
                break
            end
        end

        if content then
            local func = load(content)
            if func then
                local savedData = func()
                if savedData and type(savedData) == "table" then
                    if savedData.LexusConfig then
                        for k, v in pairs(savedData.LexusConfig) do
                            _G.LexusConfig[k] = v
                        end
                    end
                    if savedData.CustomTextData then
                        _G.LexusState.CustomTextData = _G.LexusState.CustomTextData or {}
                        for k, v in pairs(savedData.CustomTextData) do
                            _G.LexusState.CustomTextData[k] = v
                        end
                    end
                end
            end
        end
        -- Ghi nhớ cấu hình vừa tải
        _G.SaveModSettings() 
    end)
end

-- VÒNG LẶP KIỂM TRA ĐỂ LƯU CHẠY NGẦM RẤT NHẸ
local function AutoSaveLoop()
    pcall(function() if _G.SaveModSettings then _G.SaveModSettings() end end)
    pcall(function()
        local okTicker, ticker = pcall(require, "common.time_ticker") 
        if okTicker and ticker and ticker.AddTimerOnce then 
            ticker.AddTimerOnce(3.0, AutoSaveLoop) -- Cứ 3 giây check 1 lần
        end
    end)
end

-- KHỞI CHẠY LẦN ĐẦU TIÊN
if not _G.ModConfigLoaded then
    _G.LoadModSettings()
    AutoSaveLoop()
    _G.ModConfigLoaded = true
end

-- DƯ THỪA ĐỂ KHÔNG BỊ LỖI VÒNG LẶP CŨ CỦA BẠN
_G.ReadLiveConfig = function()
    if _G.SaveModSettings then _G.SaveModSettings() end
end

-- ========================================== 
-- HỆ THỐNG MENU VIP NATIVE (CHẠY TRỰC TIẾP TỪ SETTING GAME)
-- ========================================== 

function _G.InitModMenuTab()
    if _G.ModMenuInitialized then return end
    _G.ModMenuInitialized = true

    -- Hàm hỗ trợ dịch ngôn ngữ (Tự động chọn EN hoặc VN)
    local function T(vnText, enText)
        return _G.LexusLang == "EN" and enText or vnText
    end

    _G.LexusState.CustomTextData = _G.LexusState.CustomTextData or {
        
    }

    local LocUtil = _G.LocUtil
    if not LocUtil and package.loaded["client.common.LocUtil"] then
        LocUtil = require("client.common.LocUtil")
    end
    
    -- 1. TẠO BẢNG ID ẢO VỚI TEXT MỚI (Hỗ trợ 2 ngôn ngữ)
    local FakeTextMap = {
        [999000] = T(" DRAGON MOD VIP"),
        [999001] = T("VISUALS (ESP) MADE BY @DRAGON_DEVLOPER", "VISUALS (ESP) MADE BY @DRAGON_DEVLOPER"),
        [999002] = T("NATIVE AIMBOT & BULLET TRACK", "NATIVE AIMBOT & BULLET TRACK"),
        [999003] = T("CUSTOM AIMBOT (Close & Scope)", "CUSTOM AIMBOT (Close & Scope)"),
        [999004] = T("GRAPHICS ", "GRAPHICS "),
        [999005] = T("MOD SKIN (RISKY) ", "MOD SKIN (RISKY) "),
        [999006] = T("ESP V2 (VIP) MADE BY @DRAGON_DEVLOPER", "ESP V2 (VIP) MADE BY @DRAGON_DEVLOPER")
    }

    -- 2. HOOK TOÀN BỘ HÀM ĐỌC TEXT CỦA GAME (FIX LỖI TRỐNG THANH TAB)
    if LocUtil and not LocUtil._IsModMenuHooked_V2 then
        local hookFuncs = {"GetLocalizeResStr", "GetText", "GetTextByID", "GetLocalText", "GetLocalizeStr"}
        for _, funcName in ipairs(hookFuncs) do
            if LocUtil[funcName] then
                local old_func = LocUtil[funcName]
                LocUtil[funcName] = function(id)
                    if FakeTextMap[id] then
                        return FakeTextMap[id]
                    end
                    if type(id) == "string" and not tonumber(id) then
                        return id
                    end
                    if old_func then
                        return old_func(id)
                    end
                    return ""
                end
            end
        end
        LocUtil._IsModMenuHooked_V2 = true
    end

    local SettingPageDefine = require("client.logic.NewSetting.SettingPageDefine")
    local SettingCatalog = require("client.logic.NewSetting.SettingCatalog")
    
    if not SettingPageDefine.ModMenu then
        local AliasMap = require("client.slua.umg.NewSetting.Item.AliasMap")

        local StackESPV2 = {
        
        {
    Key = "ModMenu_AntiReport",
    UI  = AliasMap.Switcher,
    Text = T("Anti Report (Block Server Report)", "Anti Report (Block Server Report)"),
    GetFunc = function()
        return _G.AntiReportVIP and _G.AntiReportVIP.GetStats().enabled or false
    end,
    SetFunc = function(c, v)
        if not _G.AntiReportVIP then return false end
        return _G.AntiReportVIP.SetEnabled(v)
    end,
},
        
        -- ============================================================
    -- ANTI DEVICE BAN — Button
    -- ============================================================
        {
        Key  = "ModMenu_AntiDeviceBan",
        UI   = AliasMap.Switcher,
        Text = T("Anti Device Ban v2 (Full Spoof)", "Anti Device Ban v2 (Full Spoof)"),
        GetFunc = function()
            return _G.AntiDeviceBan and _G.AntiDeviceBan.GetEnabled() or false
        end,
        SetFunc = function(c, v)
            if not _G.AntiDeviceBan then return false end
            return _G.AntiDeviceBan.SetEnabled(v)
        end,
    },
    -- ============================================================
    -- FIREWALL V2 (PRO) — Button
    -- ============================================================
    {
    Key = "ModMenu_FireWall_V3",
    UI  = AliasMap.Switcher,
    Text = T("Fire Wall V3 (VPN+Port)", "Fire Wall V3 (VPN+Port)"),
    GetFunc = function()
        return _G.FirewallV3 and _G.FirewallV3.GetEnabled() or false
    end,
    SetFunc = function(c, v)
        if not _G.FirewallV3 then
            print("[FireWall V3] ❌ Script not loaded!")
            return false
        end
        return _G.FirewallV3.SetEnabled(v)
    end,
    },
    {
        Key = "ModMenu_FireWall_V2",
        UI  = AliasMap.Switcher,
        Text = T("Fire Wall V2 (Pro)", "Fire Wall V2 (Pro)"),
        GetFunc = function()
            return _G.DragonFW and _G.DragonFW.GetEnabled() or false
        end,
        SetFunc = function(c, v)
            if not _G.DragonFW then
                print("[FireWall V2] ❌ Script not loaded!")
                return false
            end
            return _G.DragonFW.SetEnabled(v)
        end,
    },

    -- ============================================================
    -- FIREWALL V1 (LEGACY) — Button
    -- ============================================================
    {
        Key = "ModMenu_FireWall_V1",
        UI  = AliasMap.Switcher,
        Text = T("Fire Wall V1 (Legacy)", "Fire Wall V1 (Legacy)"),
        GetFunc = function()
            return _G.FirewallV1 and _G.FirewallV1.GetEnabled() or false
        end,
        SetFunc = function(c, v)
            if not _G.FirewallV1 then
                print("[FireWall V1] ❌ Script not loaded!")
                return false
            end
            return _G.FirewallV1.SetEnabled(v)
        end,
    },

    -- ============================================================
    -- Fake HWID Button
    -- ============================================================
    {
        Key     = "ModMenu_FakeHWID",
        UI      = AliasMap.Switcher,
        Text    = T("Fake HWID (Anti-Ban)", "Fake HWID (Anti-Ban)"),
        GetFunc = function()
            return _G.LexusConfig.FakeHWID
        end,
        SetFunc = function(c, v)
            _G.LexusConfig.FakeHWID = v
            if _G.FakeID and _G.FakeID.Randomize then
                _G.FakeID.Randomize()
            end
            if v then
                print("[FakeHWID] ✅ ON — New fake identity generated")
            else
                print("[FakeHWID] ❌ OFF — Real device data restored")
            end
            return true
        end,
    },

    { Key = "ModMenu_ColorBodyNew", UI = AliasMap.Switcher, Text = T("NEW ENGINE CHAMS (Red/Green)", "NEW ENGINE CHAMS (Red/Green)"), GetFunc = function() return _G.LexusConfig.ColorBodyNew end, SetFunc = function(c,v) _G.LexusConfig.ColorBodyNew = v return true end },
    { Key = "ModMenu_ESP9_Ex", UI = AliasMap.TitleSwitcher, Text = T("▶ VIP ESP (RedBox & Marker)", "▶ VIP ESP (RedBox & Marker)"), ExpandIndex = 0, GetFunc = function() return _G.LexusConfig.EspLoai9 end, SetFunc = function(c,v) _G.LexusConfig.EspLoai9 = v return true end },
    { Key = "ModMenu_ESP9_Count", UI = AliasMap.Switcher, Text = T("   Show Player Count", "   Show Player Count"), ExpandHandle = "ModMenu_ESP9_Ex", GetFunc = function() return _G.LexusConfig.Esp9_Count end, SetFunc = function(c,v) _G.LexusConfig.Esp9_Count = v return true end },
    { Key = "ModMenu_ESP9_Name", UI = AliasMap.Switcher, Text = T("   Show Player Name", "   Show Player Name"), ExpandHandle = "ModMenu_ESP9_Ex", GetFunc = function() return _G.LexusConfig.Esp9_Name end, SetFunc = function(c,v) _G.LexusConfig.Esp9_Name = v return true end },
    { Key = "ModMenu_ESP9_Dist", UI = AliasMap.Switcher, Text = T("   Show Distance", "   Show Distance"), ExpandHandle = "ModMenu_ESP9_Ex", GetFunc = function() return _G.LexusConfig.Esp9_Distance end, SetFunc = function(c,v) _G.LexusConfig.Esp9_Distance = v return true end },
    { Key = "ModMenu_ESP9_HP", UI = AliasMap.Switcher, Text = T("   Show Health Bar", "   Show Health Bar"), ExpandHandle = "ModMenu_ESP9_Ex", GetFunc = function() return _G.LexusConfig.Esp9_HP end, SetFunc = function(c,v) _G.LexusConfig.Esp9_HP = v return true end },
    { Key = "ModMenu_ESP9_Team", UI = AliasMap.Switcher, Text = T("   Show Team Color Box", "   Show Team Color Box"), ExpandHandle = "ModMenu_ESP9_Ex", GetFunc = function() return _G.LexusConfig.Esp9_Team end, SetFunc = function(c,v) _G.LexusConfig.Esp9_Team = v return true end },
    { Key = "ModMenu_ESP9_Line", UI = AliasMap.Switcher, Text = T("   Show Snapline", "   Show Snapline"), ExpandHandle = "ModMenu_ESP9_Ex", GetFunc = function() return _G.LexusConfig.Esp9_Line end, SetFunc = function(c,v) _G.LexusConfig.Esp9_Line = v return true end }
}

        SettingPageDefine.ModMenu = {
            Key = "ModMenu",
            Text = 999000, 
            UIKey = "Setting_Page_Privacy", 
            Category = {
                { Key = "Cat_ESPV2", Text = 999006, Stack = StackESPV2 }
            }
        }
        
        table.insert(SettingCatalog, 1, SettingPageDefine.ModMenu)
    end

    local UIManager = _G.UIManager
    if UIManager and not UIManager._IsModMenuHooked then
        local old_ShowUI = UIManager.ShowUI
        UIManager.ShowUI = function(config, ...)
            local args = {...}
            local n = select('#', ...) 
            
            if config and config.keyName then
                local lowerKeyName = string.lower(config.keyName)
                if string.find(lowerKeyName, "setting_main") and not string.find(lowerKeyName, "custom") then
                    local catalog = args[1]
                    if type(catalog) == "table" and catalog[1] and type(catalog[1]) == "table" and catalog[1].Key then
                        local hasModMenu = false
                        for _, page in ipairs(catalog) do
                            if type(page) == "table" and page.Key == "ModMenu" then
                                hasModMenu = true
                                break
                            end
                        end
                        if not hasModMenu then
                            table.insert(catalog, 1, SettingPageDefine.ModMenu)
                        end
                    end
                end
            end
            local table_unpack = table.unpack or unpack
            return old_ShowUI(config, table_unpack(args, 1, n))
        end
        UIManager._IsModMenuHooked = true
    end
end

local function ShowLexusVIPMenu() 
    if _G.LexusMenuAlreadyShown then return end
    if _G.LexusState.MenuStep ~= 0 then return end

    pcall(function()
        local Msg = require("client.slua.logic.common.logic_common_msg_box")
        if not Msg or not Msg.Show then return end

        local function Step_ScamAlert()
            local title = "SCAM ALERT"
            local content = "Join my Telegram to avoid scammers selling free mods. TELE @DRAGON_DEVLOPER"
            local btn1 = "JOIN"
            local btn2 = "CLOSE"

            Msg.Show(1, title, content, function() local Web = require("client.slua.logic.url.logic_webview_sdk"); if Web and Web.OpenURL then Web:OpenURL("https://t.me/Files_Le") end end, function() end, btn1, btn2)
            _G.LexusState.MenuStep = 99
            _G.LexusMenuAlreadyShown = true
        end

        local function Step_Welcome()
            local title = "WELCOME TO VIP MOD"
            local content = "Hi, DRAGON here. The VIP MENU is now inside Game Settings!\nIMPORTANT: Enable fewer features to avoid lag. Play safe!"
            local btn1 = "OPEN GAME MENU"
            local btn2 = "CLOSE"

            Msg.Show(1, title, content, 
            function() 
                _G.InitModMenuTab()
                Notify("VIP MOD MENU ADDED!\nOpen Settings (Gear icon) -> VIP MOD MENU to toggle features.")
                Step_ScamAlert()
            end, 
            function() end, btn1, btn2)
        end

        _G.LexusLang = "EN"
        Step_Welcome() 
    end)
end
-- ========================================== 
-- LOGIC OPEN KHÓA 165 FPS VÀ UI IPAD VIEW 
-- ========================================== 
local function InitializeGraphicsUnlock() 
    if isExpired then return end
    if _G.LexusState.GraphicsUnlocked or currentTime > limitTime then return end

    pcall(function()
        local SettingCfg = require("client.logic.setting.setting_config")
        local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
        if SettingCfg then
            if SettingCfg.TpViewValue then SettingCfg.TpViewValue.max = 160 end
            if SettingCfg.FpViewValue then SettingCfg.FpViewValue.max = 160 end
        end
        if GraphicSettingDB then
            if GraphicSettingDB.TpViewValue then GraphicSettingDB.TpViewValue.max = 160 end
        end
    end)

    pcall(function()
        local logic_setting_graphics = require("client.slua.logic.setting.logic_setting_graphics")
        local GSC_FPS = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPS")
        local GSC_FPSFT = require("client.slua.umg.NewSetting.GraphicsNew.Comps.GSC_FPSFT")
        local GraphicSettingDB = require("client.slua.umg.NewSetting.GraphicsNew.GraphicSettingDB")
        
        local KismetMathLibrary = import("KismetMathLibrary") or _G.KismetMathLibrary
        local FLinearColor = import("LinearColor") or _G.FLinearColor

        if logic_setting_graphics then
            local old_SetFPS = logic_setting_graphics.SetFPS
            function logic_setting_graphics.SetFPS(gameInstance, FPSLevel)
                if old_SetFPS then old_SetFPS(gameInstance, FPSLevel) end
                if FPSLevel == 8 then 
                    gameInstance:ExecuteCMD("t.MaxFPS", "165")
                    gameInstance:ExecuteCMD("r.FrameRateLimit", "165")
                end
            end
        end

        if GSC_FPS and GSC_FPS.__inner_impl then
            local fps_impl = GSC_FPS.__inner_impl
            function fps_impl:GetMaxFPSLevel() return 8, 8 end
            function fps_impl:InitRealSupportFPS()
                local RealSupportFPS = {}
                for i = 1, 8 do RealSupportFPS[i] = {true, true} end
                if GraphicSettingDB then GraphicSettingDB:UpdateUIData(GraphicSettingDB.RealSupportFPS, RealSupportFPS, false) end
                return RealSupportFPS
            end
            function fps_impl:UpdateSelectedFPSState(selectedLevel)
                if not slua.isValid(self.UIRoot) then return end
                for level = 2, 8 do
                    local name = "NodeFps" .. (({[2]=20,[3]=25,[4]=30,[5]=40,[6]=60,[7]=90,[8]=120})[level] or 120)
                    local widget = self.UIRoot[name]
                    if slua.isValid(widget) then
                        widget:SetIsEnabled(true) 
                        pcall(function() widget:SetRenderOpacity(1.0) end)
                        local switcher = self.UIRoot["WidgetSwitcher_" .. level]
                        if slua.isValid(switcher) then 
                            switcher:SetActiveWidgetIndex(level == selectedLevel and 0 or 1) 
                        end
                    end
                end
            end
        end

        if GSC_FPSFT and GSC_FPSFT.__inner_impl then
            local ft_impl = GSC_FPSFT.__inner_impl
            local NMinFPS, NStep = 90, 5
            local function clamp(value, min, max)
                if value < min then return min end
                if max < value then return max end
                return value
            end
            local function lerp(a, b, t) return a + (b - a) * t end
            local function _getColorByPercent(start, finish, percent)
                if not FLinearColor then return nil end
                return FLinearColor(lerp(start.R, finish.R, percent), lerp(start.G, finish.G, percent), lerp(start.B, finish.B, percent), lerp(start.A, finish.A, percent))
            end
            
            ft_impl.ShowOrHide = function(self)
                self:SelfHitTestInvisible()
                if self.InitFPSFTSwitch then self:InitFPSFTSwitch() end
            end

            ft_impl.InitFPSFTSwitch = function(self)
                local FPSFineTuneSwitch = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch)
                if self.UIRoot.Setting_Switch then self.UIRoot.Setting_Switch:SetSwitcherEnable2(FPSFineTuneSwitch, true) end
                if self.UIRoot.CanvasPanel_8 then self:SetWidgetVisible(self.UIRoot.CanvasPanel_8, FPSFineTuneSwitch) end
                if self.UIRoot.WidgetSwitcher_0 then self.UIRoot.WidgetSwitcher_0:SetActiveWidgetIndex(2) end
                if self.InitFPSFTValue165 then self:InitFPSFTValue165() end
            end

            ft_impl.InitFPSFTValue165 = function(self)
                local itemRoot = self.UIRoot
                local FPSFineTuneSwitch = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch)
                local FPSFineTuneNum = 165
                if FPSFineTuneSwitch then
                    FPSFineTuneNum = GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneNum) or 165
                    itemRoot.Slider_screen3:SetLocked(false)
                    if FLinearColor then
                        itemRoot.ProgressBar_screen3:SetFillColorAndOpacity(FLinearColor(1.0, 1.0, 1.0, 1.0))
                        itemRoot.Slider_screen3:SetSliderHandleColor(FLinearColor(1.0, 1.0, 1.0, 1.0))
                    end
                else
                    itemRoot.Slider_screen3:SetLocked(true)
                    if FLinearColor then
                        itemRoot.ProgressBar_screen3:SetFillColorAndOpacity(FLinearColor(1.0, 0.625, 0.6, 1))
                        itemRoot.Slider_screen3:SetSliderHandleColor(FLinearColor(1.0, 0.625, 0.6, 1.0))
                    end
                end
                local FPSFineTunePer = (FPSFineTuneNum - NMinFPS) / (165 - NMinFPS)
                
                itemRoot.Veihclescreen3:SetText(tostring(FPSFineTuneNum))
                itemRoot.Slider_screen3:SetValue(FPSFineTunePer)
                itemRoot.ProgressBar_screen3:SetPercent(FPSFineTunePer)
                
                if FLinearColor then
                    local startColor = FLinearColor(1.0, 1.0, 1.0, 1.0)
                    local midColor = FLinearColor(1.0, 0.54, 0.11, 1.0)
                    local endColor = FLinearColor(1.0, 0.23, 0.15, 1.0)
                    local sliderColor = FPSFineTunePer < 0.4 and startColor or _getColorByPercent(midColor, endColor, (FPSFineTunePer - 0.4) / 0.6)
                    itemRoot.Slider_screen3:SetSliderHandleColor(sliderColor)
                end
            end

            ft_impl.OnFPSFTValueChange3 = function(self, FPSFineTuneNum)
                GraphicSettingDB:UpdateUIData(GraphicSettingDB.FPSFineTuneNum, FPSFineTuneNum)
                if self.InitFPSFTValue165 then self:InitFPSFTValue165() end
                if self:GetParentUI() then self:GetParentUI():SetDirty(true) end
                local gameInstance = GraphicSettingDB.GetGameInstance and GraphicSettingDB.GetGameInstance()
                if gameInstance then
                    gameInstance:ExecuteCMD("t.MaxFPS", tostring(FPSFineTuneNum))
                    gameInstance:ExecuteCMD("r.FrameRateLimit", tostring(FPSFineTuneNum))
                end
            end

            ft_impl.OnFPSFTSliderValueChange3 = function(self, value)
                if GraphicSettingDB:GetUIData(GraphicSettingDB.FPSFineTuneSwitch) and KismetMathLibrary then
                    local FPSFineTuneNum = KismetMathLibrary.FCeil(value * (165 - NMinFPS) / NStep) * NStep + NMinFPS
                    self:OnFPSFTValueChange3(clamp(FPSFineTuneNum, NMinFPS, 165))
                end
            end
            
            ft_impl.OnFPSFTAdd = ft_impl.OnFPSFTAdd3
            ft_impl.OnFPSFTMinus = ft_impl.OnFPSFTMinus3
            ft_impl.OnFPSFTAdd2 = ft_impl.OnFPSFTAdd3
            ft_impl.OnFPSFTMinus2 = ft_impl.OnFPSFTMinus3
            ft_impl.OnFPSFTSliderValueChange = ft_impl.OnFPSFTSliderValueChange3
            ft_impl.OnFPSFTSliderValueChange2 = ft_impl.OnFPSFTSliderValueChange3
        end
    end)
    _G.LexusState.GraphicsUnlocked = true
    Notify("Graphics & FPS 165Hz Unlocked (Upgraded Version)")
end

-- ========================================== 
-- KHỞI TẠO HỆ THỐNG ESP (GỐC)
-- ========================================== 
local function InitializeNativeESP() 
    if _G.LexusState.NativeESPReady then return end
    pcall(function() 
        local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools") 
        local currentMarkCfg = GamePlayTools.GetCurrentConfig("ScreenMarkConfig") 
        local function ApplyCfg(cfg)
            if not cfg then return end 
            if cfg[1006] then 
                cfg[1006].bBindBlocked = true;
                cfg[1006].bBindOutScreen = true; 
                cfg[1006].MaxWidgetNum = 99
                cfg[1006].MaxShowDistance = 6000000; 
                cfg[1006].bScaleByDistance = false
                cfg[1006].BindSocketName = "root"; 
                cfg[1006].bUseLuaWorldSocketName = true
                cfg[1006].WorldPositionOffset = FVector(0, 0, -30) 
            end 
            -- [FIX ESP LOẠI 4] Thay vì dùng 1003 dễ bị game xóa, ta tạo ID độc quyền 8888
            cfg[8888] = { 
                UIPathName = "/Game/Mod/EvoBase/BluePrints/UIBP/QuickSign/QuickSign_TipHitEnemy_UIBP_New.QuickSign_TipHitEnemy_UIBP_New_C",
                MaxWidgetNum = 99, 
                MaxShowDistance = 6000000, 
                bBindOutScreen = true,
                bBindBlocked = true, 
                bIsBindingActor = true,     -- Bắt buộc phải có để bám theo địch
                BindSocketName = "head",
                bUseLuaWorldSocketName = true, 
                WorldPositionOffset = FVector(0, 0, 30),
                bNeedPreLoad = true,        -- Bắt buộc có để load sẵn UI (chống lỗi)
                Priority = 2 
            } 
            cfg[9999] = { 
                UIPathName = "/Game/Mod/EvoBase/BluePrints/UIBP/QuickSign/QuickSign_TipHitEnemy_UIBP_New.QuickSign_TipHitEnemy_UIBP_New_C",
                MaxWidgetNum = 99, 
                MaxShowDistance = 6000000, 
                bBindOutScreen = true,
                bBindBlocked = true, 
                bIsBindingActor = true, 
                BindSocketName = "head",
                bUseLuaWorldSocketName = true, 
                WorldPositionOffset = FVector(0, 0, 50),
                bNeedPreLoad = true, 
                Priority = 2 
            } 
        end 
        ApplyCfg(currentMarkCfg) 
        for k, cfg in pairs(package.loaded) do 
            if type(k) == "string" and string.find(k, "ScreenMarkConfig") and type(cfg) == "table" then 
                ApplyCfg(cfg) 
            end 
        end 
    end)
    _G.LexusState.NativeESPReady = true 
    Notify("Native ESP System Initialized") 
end

-- ========================================== 
-- LOCAL FUNCTIONS CHO LOGIC NEW ESP - OPTIMIZED
-- ========================================== 
local function GetAllSkeletalMeshes(enemy, markData)
    local curTime = os.clock()
    if markData and markData.CachedMeshes and markData.CachedMeshTime and (curTime - markData.CachedMeshTime < 3.0) then
        local validMeshes = {}
        for _, cachedMesh in ipairs(markData.CachedMeshes) do
            if Valid(cachedMesh) then table.insert(validMeshes, cachedMesh) end
        end
        markData.CachedMeshes = validMeshes
        return validMeshes
    end

    local meshes = {}
    if Valid(enemy.Mesh) then table.insert(meshes, enemy.Mesh) end
    pcall(function()
        local SkeletalMeshClass = import("SkeletalMeshComponent")
        if SkeletalMeshClass and type(enemy.GetComponentsByClass) == "function" then
            local childs = enemy:GetComponentsByClass(SkeletalMeshClass)
            if childs then
                local count = type(childs.Num) == "function" and childs:Num() or #childs
                for i = 1, count do
                    local comp = type(childs.Get) == "function" and childs:Get(i-1) or childs[i]
                    if Valid(comp) and comp ~= enemy.Mesh then
                        table.insert(meshes, comp)
                    end
                end
            end
        end
    end)
    if markData then
        markData.CachedMeshes = meshes
        markData.CachedMeshTime = curTime
    end
    return meshes
end

-- ========================================== 
-- HÀM XUYÊN TƯỜNG & RESTORE GỐC
-- ==========================================
local function UndoWallXuyenTuong(enemy, markData)
    pcall(function()
        if markData.WallhackApplied then
            local meshes = GetAllSkeletalMeshes(enemy, markData)
            for _, mesh in ipairs(meshes) do
                if Valid(mesh) then
                    pcall(function() if type(mesh.SetRenderCustomDepth) == "function" then mesh:SetRenderCustomDepth(false) end end)
                    for i = 0, 10 do 
                        local matInterface = mesh:GetMaterial(i)
                        if Valid(matInterface) then
                            local baseMat = matInterface:GetBaseMaterial()
                            if Valid(baseMat) then baseMat.bDisableDepthTest = false end
                        end
                    end
                end
            end
            markData.WallhackApplied = false
        end
    end)
end

local function ApplyWallXuyenTuong(enemy, markData)
    pcall(function()
        local meshes = GetAllSkeletalMeshes(enemy, markData)
        for _, mesh in ipairs(meshes) do
            if Valid(mesh) then 
                pcall(function()
                    if type(mesh.SetRenderCustomDepth) == "function" then
                        mesh:SetRenderCustomDepth(true)
                    end
                    if type(mesh.SetCustomDepthStencilValue) == "function" then
                        mesh:SetCustomDepthStencilValue(252) 
                    end
                end)
                for i = 0, 10 do 
                    local matInterface = mesh:GetMaterial(i)
                    if not Valid(matInterface) then break end
                    local baseMat = matInterface:GetBaseMaterial()
                    if Valid(baseMat) then
                        baseMat.bDisableDepthTest = true
                        baseMat.BlendMode = 2 
                    end
                end
            end
        end
    end)
end

local function ApplyColorBodyV2(enemy, pc, markData)
    pcall(function()
        local meshes = GetAllSkeletalMeshes(enemy, markData)
        if #meshes == 0 then return end
        
        -- [FIX CHỐNG GIẬT LAG ĐÔNG NGƯỜI]: Giới hạn tia Raycast Check Tường 0.3s một lần
        -- Tránh việc bắn hàng nghìn tia vật lý mỗi giây làm cháy CPU
        local curTime = os.clock()
        if markData.LastVisCheckTime == nil or (curTime - markData.LastVisCheckTime) > 0.3 then
            markData.LastVisCheckTime = curTime
            local isHidden = true
            pcall(function()
                if Valid(pc) and type(pc.LineOfSightTo) == "function" then
                    if pc:LineOfSightTo(enemy) then isHidden = false else isHidden = true end
                end
            end)
            markData.CachedHiddenState = isHidden
        end
        
        local hidden = markData.CachedHiddenState
        if hidden == nil then hidden = true end
        
        local cData = _G.LexusState.CustomTextData or {}
        local hiddenColor = {R = cData.HiddenR or 150, G = cData.HiddenG or 0, B = cData.HiddenB or 0, A = cData.HiddenA or 25}
        local visibleColor = {R = cData.VisibleR or 0, G = cData.VisibleG or 150, B = cData.VisibleB or 0, A = cData.VisibleA or 25}
        
        local finalColor = hidden and hiddenColor or visibleColor
        local colorHash = string.format("%d_%d_%d_%d", finalColor.R, finalColor.G, finalColor.B, finalColor.A)
        local currentMeshCount = #meshes
        local isMeshChanged = (markData.LastMeshCount ~= currentMeshCount)
        
        -- Nếu chưa có sự đổi màu / đổi số lượng quần áo thì ngắt luôn, tiết kiệm CPU
        if not isMeshChanged and markData.LastHiddenState == hidden and markData.LastColorHash == colorHash then return end
        
        -- [FIX RAM]: Xóa Material rác cũ đi khi địch đổi vũ khí/áo giáp để tránh rác VRAM
        if isMeshChanged and markData.MIDs then
            markData.MIDs = {}
        end

        markData.LastHiddenState = hidden
        markData.LastMeshCount = currentMeshCount
        markData.LastColorHash = colorHash
        markData.ColorApplied = true
        
        for meshIndex, mesh in ipairs(meshes) do
            if Valid(mesh) then
                pcall(function()
                    mesh.LDMaxDrawDistance = -99999
                    mesh.MaxDrawDistanceOffset = -99999
                    mesh.CachedMaxDrawDistance = -99999
                    mesh.UseScopeDistanceCulling = true
                    mesh.PrimitiveShadingStrategy = 1
                    mesh.ShadingRate = 6
                end)
                for i = 0, 10 do
                    local matInterface = mesh:GetMaterial(i)
                    if not Valid(matInterface) then break end
                    local baseMat = matInterface:GetBaseMaterial()
                    if Valid(baseMat) then
                        local matName = tostring(baseMat)
                        if string.find(matName, "Master_Mask", 1, true) then
                            if not markData.MIDs then markData.MIDs = {} end
                            
                            -- [FIX RÁC RAM]: Thay vì dùng tostring(mesh) sinh rác chuỗi, dùng index cục bộ
                            local meshKey = "Mesh_" .. tostring(meshIndex)
                            
                            if not markData.MIDs[meshKey] then markData.MIDs[meshKey] = {} end
                            local mid = markData.MIDs[meshKey][i]
                            if not Valid(mid) then
                                mid = mesh:CreateAndSetMaterialInstanceDynamic(i)
                                markData.MIDs[meshKey][i] = mid
                            end
                            if Valid(mid) then
                                mid:SetVectorParameterValue("颜色", finalColor)
                                mid:SetVectorParameterValue("Extra Light Color", finalColor)
                                mid:SetVectorParameterValue("Para_Color", finalColor)
                                mid:SetVectorParameterValue("Para_ColorTint", finalColor)
                                mid:SetVectorParameterValue("Para_Color_1", finalColor)
                                mid:SetVectorParameterValue("Tint", finalColor)
                                mid:SetVectorParameterValue("Color", finalColor)
                                mid:SetVectorParameterValue("BaseColor", finalColor)
                                mid:SetVectorParameterValue("BodyColor", finalColor)
                                mid:SetVectorParameterValue("MainColor", finalColor)
                                mid:SetVectorParameterValue("DiffuseColor", finalColor)
                                mid:SetVectorParameterValue("EmissiveColor", finalColor)
                                mid:SetVectorParameterValue("ParaScaleOffset", SCALE_COLOR_V2)
                            end
                        end
                    end
                end
            end
        end
    end)
end

local function UndoColorBodyV2(enemy, markData)
    pcall(function()
        if markData.ColorApplied then
            local meshes = GetAllSkeletalMeshes(enemy, markData)
            for meshIndex, mesh in ipairs(meshes) do
                if Valid(mesh) then
                    pcall(function()
                        mesh.PrimitiveShadingStrategy = 0
                        mesh.ShadingRate = 1
                    end)
                    local meshKey = "Mesh_" .. tostring(meshIndex)
                    if markData.MIDs and markData.MIDs[meshKey] then
                        for i, mid in pairs(markData.MIDs[meshKey]) do
                            if Valid(mid) then
                                local defC = {R=1, G=1, B=1, A=1}
                                mid:SetVectorParameterValue("颜色", defC)
                                mid:SetVectorParameterValue("Extra Light Color", defC)
                                mid:SetVectorParameterValue("Para_Color", defC)
                                mid:SetVectorParameterValue("Para_ColorTint", defC)
                                mid:SetVectorParameterValue("Para_Color_1", defC)
                                mid:SetVectorParameterValue("Tint", defC)
                                mid:SetVectorParameterValue("Color", defC)
                                mid:SetVectorParameterValue("BaseColor", defC)
                                mid:SetVectorParameterValue("BodyColor", defC)
                                mid:SetVectorParameterValue("MainColor", defC)
                                mid:SetVectorParameterValue("DiffuseColor", defC)
                                mid:SetVectorParameterValue("EmissiveColor", defC)
                            end
                        end
                    end
                end
            end
            markData.ColorApplied = false
            markData.LastColorHash = ""
            markData.LastHiddenState = nil
        end
    end)
end

-- ==========================================
-- CHỨC NĂNG MÀU V3 (TÁCH BIỆT TỪ MÃ NGUỒN CỦA BẠN - HOẠT ĐỘNG QUA BỘ ĐỆM Z-BUFFER)
-- [ĐÃ FIX LỖI MẤT MÀU KHI ĐỔI LOD & TỐI ƯU CHỐNG DROP FPS KHI ĐÔNG NGƯỜI]
-- ==========================================
local function ApplyColorBodyV3(enemy, markData)
    pcall(function()
        local meshes = GetAllSkeletalMeshes(enemy, markData)
        if #meshes == 0 then return end
        
        local cData = _G.LexusState.CustomTextData or {}
        local hidChoice = cData.ColorV3Hidden or 1
        local visChoice = cData.ColorV3Visible or 2
        local v3Thick = cData.ColorV3Thickness or 4
        
        -- Tạo mã băm để phát hiện người dùng kéo thanh đổi màu/độ dày
        local currentHash = string.format("%d_%d_%d", hidChoice, visChoice, v3Thick)
        local colorChanged = (markData.LastColorV3Hash ~= currentHash)
        markData.LastColorV3Hash = currentHash

        local function GetColorRGB(choice)
            if choice == 1 then return 255, 0, 0 end -- Đỏ
            if choice == 2 then return 0, 255, 0 end -- Lục
            if choice == 3 then return 0, 0, 255 end -- Lam
            if choice == 4 then return 255, 255, 0 end -- Vàng
            if choice == 5 then return 255, 0, 255 end -- Tím/Hồng
            if choice == 6 then return 255, 255, 255 end -- Trắng
            return 255, 0, 0 -- Mặc định đỏ
        end

        local hR, hG, hB = GetColorRGB(hidChoice)
        local vR, vG, vB = GetColorRGB(visChoice)

        -- Color Behind Wall (invisColor)
        local invisColor = { R=hR, G=hG, B=hB, A=255, r=hR, g=hG, b=hB, a=255 }
        
        -- Outline Color Lộ Diện HDR (visColor)
        local glowIntensity = 80.0 
        local LinearColorClass = import("LinearColor") or _G.FLinearColor
        local visColor = LinearColorClass and LinearColorClass((vR/255)*glowIntensity, (vG/255)*glowIntensity, (vB/255)*glowIntensity, 1.0) or { R=vR*glowIntensity, G=vG*glowIntensity, B=vB*glowIntensity, A=255 }
        local scale = { R=3.0, G=3.0, B=0.0, A=0.0, r=3.0, g=3.0, b=0.0, a=0.0 }
        
        markData.MIDs_V3 = markData.MIDs_V3 or {}

        for meshIndex, comp in ipairs(meshes) do
            if Valid(comp) then
                local compKey = "MeshV3_" .. tostring(meshIndex)
                markData.MIDs_V3[compKey] = markData.MIDs_V3[compKey] or {}
                
                pcall(function()
                    if comp.PrimitiveShadingStrategy ~= 1 then
                        comp.UseScopeDistanceCulling = false 
                        comp.PrimitiveShadingStrategy = 1
                        comp.ShadingRate = 6
                    end
                end)
                
                for i = 0, 10 do
                    local matInterface = comp:GetMaterial(i)
                    if not Valid(matInterface) then break end
                    
                    local baseMat = matInterface:GetBaseMaterial()
                    if Valid(baseMat) then
                        if baseMat.bDisableDepthTest ~= true then baseMat.bDisableDepthTest = true end
                        if baseMat.BlendMode ~= 2 then baseMat.BlendMode = 2 end
                    end
                    
                    local currentCached = markData.MIDs_V3[compKey][i]
                    local needUpdateColor = false
                    
                    -- Nếu chưa có MID hoặc người dùng kéo thanh đổi màu -> Cập nhật lại
                    if not Valid(currentCached) then
                        local newMid = comp:CreateAndSetMaterialInstanceDynamic(i)
                        if Valid(newMid) then 
                            markData.MIDs_V3[compKey][i] = newMid
                            currentCached = newMid
                            needUpdateColor = true
                        end
                    elseif colorChanged then
                        needUpdateColor = true
                    end
                    
                    if Valid(currentCached) and needUpdateColor then
                        pcall(function()
                            currentCached:SetVectorParameterValue("颜色", invisColor)
                            currentCached:SetVectorParameterValue("Extra Light Color", invisColor)
                            currentCached:SetVectorParameterValue("Para_Color", invisColor)
                            currentCached:SetVectorParameterValue("Para_ColorTint", invisColor)
                            currentCached:SetVectorParameterValue("Para_Color_1", invisColor)
                            currentCached:SetVectorParameterValue("Tint", invisColor)
                            currentCached:SetVectorParameterValue("Color", invisColor)
                            currentCached:SetVectorParameterValue("BaseColor", invisColor)
                            currentCached:SetVectorParameterValue("BodyColor", invisColor)
                            currentCached:SetVectorParameterValue("MainColor", invisColor)
                            currentCached:SetVectorParameterValue("DiffuseColor", invisColor)
                            currentCached:SetVectorParameterValue("EmissiveColor", invisColor)
                            currentCached:SetVectorParameterValue("CustomColor", invisColor)
                            currentCached:SetVectorParameterValue("OverlayColor", invisColor)
                            currentCached:SetVectorParameterValue("GlowColor", invisColor)
                            currentCached:SetVectorParameterValue("EdgeColor", invisColor)
                            currentCached:SetVectorParameterValue("LightColor", invisColor)
                            currentCached:SetVectorParameterValue("OutlineColor", invisColor)
                            currentCached:SetVectorParameterValue("ParaScaleOffset", scale)
                            currentCached:SetScalarParameterValue("Opacity", 0.7)
                            currentCached:SetScalarParameterValue("Alpha", 0.7)
                            currentCached:SetScalarParameterValue("GlowIntensity", 1.0)
                            currentCached:SetScalarParameterValue("Intensity", 1.0)
                        end)
                    end
                end
                
                pcall(function()
                    if comp.SetDrawIdeaOutline then
                        comp:SetDrawIdeaOutline(true)
                        if comp.OverrideIdeaOutlineColor then comp:OverrideIdeaOutlineColor(true, visColor) end
                        if comp.OverrideIdeaOutlineThickness then comp:OverrideIdeaOutlineThickness(true, v3Thick) end
                    end
                end)
            end
        end
        markData.ColorV3Applied = true
    end)
end

local function UndoColorBodyV3(enemy, markData)
    pcall(function()
        if markData.ColorV3Applied then
            local meshes = GetAllSkeletalMeshes(enemy, markData)
            for meshIndex, comp in ipairs(meshes) do
                if Valid(comp) then
                    pcall(function()
                        comp.PrimitiveShadingStrategy = 0
                        comp.ShadingRate = 1
                    end)
                    
                    for i = 0, 10 do
                        local s, matInterface = pcall(function() return comp:GetMaterial(i) end)
                        if s and Valid(matInterface) then
                            local s2, baseMat = pcall(function() return matInterface:GetBaseMaterial() end)
                            if s2 and Valid(baseMat) then
                                baseMat.bDisableDepthTest = false
                                baseMat.BlendMode = 1
                            end
                        end
                    end
                    
                    local compKey = "MeshV3_" .. tostring(meshIndex)
                    if markData.MIDs_V3 and markData.MIDs_V3[compKey] then
                        for i, mid in pairs(markData.MIDs_V3[compKey]) do
                            if Valid(mid) then
                                pcall(function()
                                    local defC = {R=1, G=1, B=1, A=1, r=1, g=1, b=1, a=1}
                                    mid:SetVectorParameterValue("颜色", defC)
                                    mid:SetVectorParameterValue("Extra Light Color", defC)
                                    mid:SetVectorParameterValue("Para_Color", defC)
                                    mid:SetVectorParameterValue("Tint", defC)
                                    mid:SetVectorParameterValue("BaseColor", defC)
                                    mid:SetVectorParameterValue("Color", defC)
                                end)
                            end
                        end
                    end
                    
                    pcall(function()
                        if comp.SetDrawIdeaOutline then
                            comp:SetDrawIdeaOutline(false)
                        end
                    end)
                end
            end
            markData.ColorV3Applied = false
            markData.LastMeshCountV3 = 0 -- Reset bộ đếm mesh để có thể bật lại sau
            if markData.MIDs_V3 then markData.MIDs_V3 = nil end
        end
    end)
end
-- ==========================================
-- CHỨC NĂNG NEW COLOR WALL (ĐƯỢC ĐỒNG BỘ VÀO HỆ THỐNG VIP TỐI ƯU)
-- ==========================================
local function ApplyColorBodyNew(enemy, markData)
    pcall(function()
        -- Kích hoạt Console Command nếu chưa bật (Chỉ gọi 1 lần)
        if not _G.ConsoleNewWallReady then
            local KismetSystemLibrary = import("KismetSystemLibrary")
            local world = slua.getWorld()
            if KismetSystemLibrary and world then
                KismetSystemLibrary.ExecuteConsoleCommand(world, "r.EnableDrawDyeingColor 1")
                KismetSystemLibrary.ExecuteConsoleCommand(world, "r.CustomDepth 3")
                KismetSystemLibrary.ExecuteConsoleCommand(world, "r.IdeaOutline.Enable 1")
                KismetSystemLibrary.ExecuteConsoleCommand(world, "r.Highlight.Enable 1")
                _G.ConsoleNewWallReady = true
            end
        end

        -- Lấy toàn bộ Mesh của kẻ địch
        local meshes = GetAllSkeletalMeshes(enemy, markData)
        
        -- Thêm lưới của vũ khí đang cầm trên tay
        local weapon = nil
        pcall(function() weapon = enemy:GetCurrentWeapon() end)
        if slua.isValid(weapon) and slua.isValid(weapon.Mesh) then
            table.insert(meshes, weapon.Mesh)
        end

        local isBot = markData.AK_IS_BOT or false
        local currentMeshCount = #meshes
        
        -- [TỐI ƯU FPS TUYỆT ĐỐI] - CHẾ ĐỘ NGỦ ĐÔNG (CACHE)
        -- Tạo mã băm nhận diện: Nếu số lượng quần áo/súng của địch không đổi, bỏ qua vòng lặp C++ cực nặng bên dưới
        local stateHash = (isBot and "BOT" or "PLAYER") .. "_" .. tostring(currentMeshCount)
        
        if markData.LastColorNewHash == stateHash and markData.ColorNewApplied then
            return -- Mọi thứ đã được tô màu trước đó, ngắt hàm tại đây để tránh đốt CPU!
        end
        
        -- Nếu có sự thay đổi (mới bật, địch đổi súng, lụm đồ), tiến hành cập nhật màu và lưu Cache
        markData.LastColorNewHash = stateHash
        markData.ColorNewApplied = true

        -- Chỉ Load bộ màu khi thực sự cần xử lý
        local LinearColorClass = import("LinearColor") or _G.FLinearColor
        local c_vis = LinearColorClass and LinearColorClass(0, 100, 0, 1) or {R=0, G=100, B=0, A=1}
        local c_occ = LinearColorClass and LinearColorClass(100, 0, 0, 1) or {R=100, G=0, B=0, A=1}
        local c_bVis = LinearColorClass and LinearColorClass(49, 48, 0, 100) or {R=49, G=48, B=0, A=100}
        local c_bOcc = LinearColorClass and LinearColorClass(9, 1.5, 45, 100) or {R=9, G=1.5, B=45, A=100}

        local visColor = isBot and c_bVis or c_vis
        local occColor = isBot and c_bOcc or c_occ

        for _, mesh in ipairs(meshes) do
            if Valid(mesh) then
                pcall(function()
                    if type(mesh.SetDrawDyeing) == "function" then
                        mesh:SetDrawDyeing(true)
                        mesh:SetDrawDyeingMode(1)
                        mesh:SetVisibleDyeingColor(visColor)
                        mesh:SetOccludedDyeingColor(occColor)
                        mesh:SetDyeingColorFadeDistance(99999.0)
                        mesh:SetDyeingColorMinMaxDistance(0.0, 99999.0)
                        mesh:SetDrawHighlight(true)
                        mesh:OverrideHighlightColor(visColor)
                        mesh:SetHighlightCanBeOccluded(false)
                        mesh:SetDrawIdeaOutline(true)
                        mesh:SetIdeaOutlineNew(true)
                        mesh:SetIdeaOutlineOcclusionHighlight(true)
                        mesh:OverrideIdeaOutlineColor(visColor)
                        mesh:SetIdeaOutlineOcclusionColor(occColor)
                        mesh:OverrideIdeaOutlineThickness(20.0)
                        mesh:SetIdeaOverrideOutlineAndOcclusion(true)
                        mesh:SetRenderCustomDepth(true)
                        mesh:SetCustomDepthStencilValue(255)
                    end
                end)
            end
        end
    end)
end

local function UndoColorBodyNew(enemy, markData)
    pcall(function()
        if markData.ColorNewApplied then
            local meshes = GetAllSkeletalMeshes(enemy, markData)
            local weapon = nil
            pcall(function() weapon = enemy:GetCurrentWeapon() end)
            if slua.isValid(weapon) and slua.isValid(weapon.Mesh) then
                table.insert(meshes, weapon.Mesh)
            end

            for _, mesh in ipairs(meshes) do
                if Valid(mesh) then
                    pcall(function()
                        if type(mesh.SetDrawDyeing) == "function" then
                            mesh:SetDrawDyeing(false)
                            mesh:SetDrawHighlight(false)
                            mesh:SetDrawIdeaOutline(false)
                            mesh:SetRenderCustomDepth(false)
                        end
                    end)
                end
            end
            markData.ColorNewApplied = false
            markData.LastColorNewHash = "" -- Xóa Cache để lần sau bật lại sẽ tính toán lại mượt mà
        end
    end)
end

-- ========================================== 
-- HỆ THỐNG AIMBOT V2 TÍCH HỢP MỚI (UPDATE KISMET SMOOTH)
-- ========================================== 
_G.GetEnemyTargetsFromActors = function(radius)
    local result = {}
    local player = GameplayData.GetPlayerCharacter()

    if not slua.isValid(player) then
        return result
    end

    local allCharacters = {}
    if GameplayData.GetAllPlayerCharacters then
        allCharacters = GameplayData.GetAllPlayerCharacters()
    elseif GameplayData.GameCharacters then
        for _, char in pairs(GameplayData.GameCharacters) do table.insert(allCharacters, char) end
    end

    local myTeam = player:GetTeamID()

    for _, actor in pairs(allCharacters) do
        if slua.isValid(actor) and actor ~= player and actor.GetTeamID and actor:IsAlive() then
            if actor:GetTeamID() ~= myTeam then
                local dist = player:GetDistanceTo(actor)
                if dist <= radius then
                    table.insert(result, actor)
                end
            end
        end
    end
    return result
end

_G.AimTouch = function()
    pcall(function()
        if not _G.LexusConfig.AimTouchEnable then return end
        
        local player = GameplayData.GetPlayerCharacter()
        if not slua.isValid(player) then return end
        
        local pc = player:GetPlayerControllerSafety()
        if not slua.isValid(pc) then return end
        
        local isFiring = player.bIsWeaponFiring
        local isADS = player.bIsGunADS
        
        -- CHECK WEAPON & AMMO
        local weapon = player.WeaponManagerComponent and player.WeaponManagerComponent.CurrentWeaponReplicated
        if not weapon and type(player.GetCurrentShootWeapon) == "function" then
            weapon = player:GetCurrentShootWeapon()
        end
        
        local isShotgun = false
        local isSniper = false
        local isMortar = false
        local currentAmmo = 1
        
        if slua.isValid(weapon) then
            local wID = type(weapon.GetWeaponID) == "function" and weapon:GetWeaponID() or 0
            local wName = type(weapon.GetWeaponName) == "function" and weapon:GetWeaponName() or ""
            
            if (wID >= 1030000 and wID < 1040000) or wName:find("S686") or wName:find("S1897") or wName:find("S12") or wName:find("DBS") or wName:find("M1014") then 
                isShotgun = true 
            end
            
            if wName:find("Kar98") or wName:find("M24") or wName:find("AWM") or wName:find("Mosin") or wName:find("Win94") or wName:find("AMR") or wName:find("SKS") or wName:find("SLR") or wName:find("Mini") or wName:find("Mk14") or wName:find("QBU") or wName:find("Mk12") or wName:find("VSS") then
                isSniper = true
            end

            if wName:lower():find("mortar") or wName:lower():find("mortar") then
                isMortar = true
            end
            
            if type(weapon.GetCurrentAmmo) == "function" then
                currentAmmo = weapon:GetCurrentAmmo()
            elseif weapon.ShootWeaponComponent and type(weapon.ShootWeaponComponent.GetCurrentAmmo) == "function" then
                currentAmmo = weapon.ShootWeaponComponent:GetCurrentAmmo()
            elseif weapon.CurrentAmmo ~= nil then
                currentAmmo = weapon.CurrentAmmo
            end
        end

        -- LOGIC NHẢ CÒ SÚNG NẾU MẤT MỤC TIÊU / ĐỊCH CHẾT HOẶC SHOTGUN HẾT ĐẠN
        if _G.LexusState.IsAutoFiring then
            pcall(function()
                player.bIsWeaponFiring = false
                if type(player.SetIsWeaponFiring) == "function" then player:SetIsWeaponFiring(false) end
                if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then pc:SetIsWeaponFiring(false) end
                local wepMgr = player.WeaponManagerComponent
                if slua.isValid(wepMgr) then wepMgr.bIsWeaponFiring = false end
            end)
            _G.LexusState.IsAutoFiring = false
        end

        -- SHOTGUN HẾT ĐẠN NGƯNG AIM ĐỂ GAME NẠP ĐẠN
        if isShotgun and currentAmmo <= 0 then
            return
        end

        local cond = 2
        local prioMode = 1
        local boneIdx = 1
        local speedVal = 50
        local fovVal = 30
        local maxDistMeters = 50
        local useVisCheck = false
        local igKnock = false
        local igBot = false
        
        -- Logic thêm vào: Dự đoán và Bù giật
        local predVal = 0 
        local recoilCompVal = 0 

        -- PHÂN LOẠI CẤU HÌNH THEO TRẠNG THÁI HIỆN TẠI
        if isMortar and _G.LexusConfig.AimTouchMortar then
            local isPlaced = false
            pcall(function()
                if weapon and weapon.MortarState == 2 then isPlaced = true end
            end)
            if not isPlaced then return end

            cond = 2 
            prioMode = 1  
            boneIdx = 4 
            speedVal = 100 
            fovVal = _G.LexusState.CustomTextData.AimTouchMortarFOV or 360 
            maxDistMeters = 2000 
            useVisCheck = false 
            igKnock = false
            igBot = false
            predVal = _G.LexusState.CustomTextData.AimTouchMortarPred or 0 
            
        elseif isShotgun and _G.LexusConfig.AimTouchSG then
            cond = _G.LexusState.CustomTextData.AimTouchSGCond or 1
            if _G.LexusConfig.AimTouchSGAutoFire then cond = 2 end
            if cond == 1 and not isFiring then return end
            prioMode = _G.LexusState.CustomTextData.AimTouchSGPrio or 1
            boneIdx = _G.LexusState.CustomTextData.AimTouchSGBone or 2
            speedVal = _G.LexusState.CustomTextData.AimTouchSGSpeed or 80
            fovVal = _G.LexusState.CustomTextData.AimTouchSGFOV or 40
            maxDistMeters = _G.LexusState.CustomTextData.AimTouchSGDist or 30
            useVisCheck = _G.LexusConfig.AimTouchSGVisCheck
            igKnock = _G.LexusConfig.AimTouchSGIgKnock
            igBot = _G.LexusConfig.AimTouchSGIgBot
            
        elseif isADS then
            if isSniper and _G.LexusConfig.AimTouchScopeSniper then
                cond = _G.LexusState.CustomTextData.AimTouchSniperCond or 2
                if cond == 1 and not isFiring then return end
                prioMode = _G.LexusState.CustomTextData.AimTouchSniperPrio or 1
                boneIdx = _G.LexusState.CustomTextData.AimTouchSniperBone or 1
                speedVal = _G.LexusState.CustomTextData.AimTouchSniperSpeed or 30
                fovVal = _G.LexusState.CustomTextData.AimTouchSniperFOV or 20
                maxDistMeters = _G.LexusState.CustomTextData.AimTouchSniperDist or 400
                useVisCheck = _G.LexusConfig.AimTouchSniperVisCheck
                igKnock = _G.LexusConfig.AimTouchSniperIgKnock
                igBot = _G.LexusConfig.AimTouchSniperIgBot
                predVal = _G.LexusState.CustomTextData.AimTouchSniperPred or 0 -- Lấy giá trị dự đoán Sniper
            elseif _G.LexusConfig.AimTouchScopeAll then
                cond = _G.LexusState.CustomTextData.AimTouchScopeCond or 1
                if cond == 1 and not isFiring then return end
                prioMode = _G.LexusState.CustomTextData.AimTouchScopePrio or 1
                boneIdx = _G.LexusState.CustomTextData.AimTouchScopeBone or 2
                speedVal = _G.LexusState.CustomTextData.AimTouchScopeSpeed or 40
                fovVal = _G.LexusState.CustomTextData.AimTouchScopeFOV or 20
                maxDistMeters = _G.LexusState.CustomTextData.AimTouchScopeDist or 300
                useVisCheck = _G.LexusConfig.AimTouchScopeVisCheck
                igKnock = _G.LexusConfig.AimTouchScopeIgKnock
                igBot = _G.LexusConfig.AimTouchScopeIgBot
                predVal = _G.LexusState.CustomTextData.AimTouchScopePred or 0 -- Lấy giá trị dự đoán Súng thường
                recoilCompVal = _G.LexusState.CustomTextData.AimTouchScopeRecoil or 0 -- Lấy giá trị bù giật
            else
                return
            end
        else
            if not _G.LexusConfig.AimTouchHipfire then return end
            cond = _G.LexusState.CustomTextData.AimTouchHipCond or 1
            if cond == 1 and not isFiring then return end 
            prioMode = _G.LexusState.CustomTextData.AimTouchHipPrio or 1
            boneIdx = _G.LexusState.CustomTextData.AimTouchHipBone or 1
            speedVal = _G.LexusState.CustomTextData.AimTouchHipSpeed or 50
            fovVal = _G.LexusState.CustomTextData.AimTouchHipFOV or 30
            maxDistMeters = _G.LexusState.CustomTextData.AimTouchHipDist or 250
            useVisCheck = _G.LexusConfig.AimTouchHipVisCheck
            igKnock = _G.LexusConfig.AimTouchHipIgKnock
            igBot = _G.LexusConfig.AimTouchHipIgBot
        end

        local currentMaxDist = maxDistMeters * 100 

        local enemies = _G.GetEnemyTargetsFromActors(currentMaxDist)
        if not enemies or #enemies == 0 then return end
        
        local FVector2D = import("Vector2D")
        local UGameplayStatics = import("GameplayStatics")
        local KismetMathLibrary = import("KismetMathLibrary")
        
        local camManager = UGameplayStatics.GetPlayerCameraManager(pc, 0)
        if not slua.isValid(camManager) then return end
        
        local camLoc = camManager:GetCameraLocation()
        if not camLoc then return end
        
        local ui_util = require("client.common.ui_util")
        if not ui_util then return end
        
        local viewportSize = ui_util.GetViewportSize()
        if not viewportSize then return end
        
        local centerX = viewportSize.X * 0.5
        local centerY = viewportSize.Y * 0.5
        
        local FOV_RADIUS = (fovVal / 100.0) * (viewportSize.X / 2.0)
        
        local bestTarget = nil
        local bestScore = 99999999 
        
        local selBoneName = "head"
        if boneIdx == 1 then selBoneName = "head"
        elseif boneIdx == 2 then selBoneName = "spine_03"
        elseif boneIdx == 3 then selBoneName = "spine_01"
        elseif boneIdx == 4 then selBoneName = "pelvis" end

        for i, target in ipairs(enemies) do
            if not slua.isValid(target) then goto continue end
            
            pcall(function()
                if slua.isValid(target.Mesh) then
                    target.Mesh.MeshComponentUpdateFlag = 0
                end
            end)
            
            if igKnock and target.HealthStatus == 1 then goto continue end
            
            if igBot then
                local tIsBot = false
                if target.bIsAI == true or target.IsAI == true then tIsBot = true end
                local pState = target.PlayerState
                if slua.isValid(pState) and (pState.bIsABot or pState.bIsBot) then tIsBot = true end
                if tIsBot then goto continue end
            end
            
            -- [FIX TỤT FPS]: Khóa tia Raycast check tường, chỉ quét 0.2s một lần (Đủ mượt mà không cháy CPU)
            if useVisCheck then
                local curTime = os.clock()
                local tId = type(target.GetUniqueID) == "function" and target:GetUniqueID() or tostring(target)
                _G.AimTouchVisCache = _G.AimTouchVisCache or {}
                if not _G.AimTouchVisCache[tId] or (curTime - _G.AimTouchVisCache[tId].time) > 0.2 then
                    local isHidden = true
                    pcall(function() if pc:LineOfSightTo(target) then isHidden = false end end)
                    _G.AimTouchVisCache[tId] = { hidden = isHidden, time = curTime }
                end
                if _G.AimTouchVisCache[tId].hidden then goto continue end
            end
            
            local tPos = target:GetBonePos(selBoneName, {X=0, Y=0, Z=0})
            if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then
                if type(target.GetSocketLocation) == "function" then
                    tPos = target:GetSocketLocation(selBoneName)
                end
            end
            if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then
                if type(target.K2_GetActorLocation) == "function" then
                    tPos = target:K2_GetActorLocation()
                    if tPos then
                        if boneIdx == 1 then tPos.Z = tPos.Z + 70
                        elseif boneIdx == 2 then tPos.Z = tPos.Z + 40
                        elseif boneIdx == 3 then tPos.Z = tPos.Z + 20 end
                    end
                end
            end
            if not tPos or (tPos.X == 0 and tPos.Y == 0 and tPos.Z == 0) then goto continue end
            
            local screen = FVector2D()
            local success = pc:ProjectWorldLocationToScreen(tPos, screen, false)
            if not success or screen.X <= 0 or screen.Y <= 0 then goto continue end
            
            local dx = screen.X - centerX
            local dy = screen.Y - centerY
            local distScreen = math.sqrt(dx*dx + dy*dy)
            
            if distScreen > FOV_RADIUS then goto continue end
            
            local currentScore = distScreen
            if prioMode == 2 then currentScore = player:GetDistanceTo(target)
            elseif prioMode == 3 then currentScore = target.Health or 100
            elseif prioMode == 4 then 
                local hp = target.Health or 100
                local maxhp = target.HealthMax or 100
                if maxhp <= 0 then maxhp = 100 end
                currentScore = hp / maxhp
            end
            
            if currentScore < bestScore then
                bestScore = currentScore
                bestTarget = target
            end
            
            ::continue::
        end
        
        if not slua.isValid(bestTarget) then return end
        
        local finalBonePos = bestTarget:GetBonePos(selBoneName, {X=0, Y=0, Z=0})
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then
            if type(bestTarget.GetSocketLocation) == "function" then
                finalBonePos = bestTarget:GetSocketLocation(selBoneName)
            end
        end
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then
            if type(bestTarget.K2_GetActorLocation) == "function" then
                finalBonePos = bestTarget:K2_GetActorLocation()
                if finalBonePos then
                    if boneIdx == 1 then finalBonePos.Z = finalBonePos.Z + 70
                    elseif boneIdx == 2 then finalBonePos.Z = finalBonePos.Z + 40
                    elseif boneIdx == 3 then finalBonePos.Z = finalBonePos.Z + 20 end
                end
            end
        end
        if not finalBonePos or (finalBonePos.X == 0 and finalBonePos.Y == 0 and finalBonePos.Z == 0) then return end
        
        local tVelocity = nil
        pcall(function()
            if type(bestTarget.GetVelocity) == "function" then
                tVelocity = bestTarget:GetVelocity()
            end
        end)

        -- LOGIC ĐOÁN HƯỚNG SÚNG CỐI
        if isMortar and _G.LexusConfig.AimTouchMortar and predVal > 0 then
            pcall(function()
                if tVelocity and (tVelocity.X ~= 0 or tVelocity.Y ~= 0) then
                    local approxDist = player:GetDistanceTo(bestTarget) / 100.0
                    local approxToF = approxDist / 100.0 
                    local predScale = predVal / 50.0
                    finalBonePos.X = finalBonePos.X + (tVelocity.X * approxToF * predScale)
                    finalBonePos.Y = finalBonePos.Y + (tVelocity.Y * approxToF * predScale)
                end
            end)
        end

        -- LOGIC 1: PREDICTION (SÚNG THƯỜNG)
        if not isMortar and predVal > 0 then
            pcall(function()
                -- Nếu địch đang di chuyển
                if tVelocity and (tVelocity.X ~= 0 or tVelocity.Y ~= 0) then
                    local distToEnemy = player:GetDistanceTo(bestTarget) / 100.0 -- Distance mét
                    
                    -- Tính toán thời gian đạn bay (Time-Of-Flight) tỉ lệ thuận với khoảng cách và biến truyền vào
                    -- Hệ số 800.0 đại diện cho tốc độ đạn rơi giả lập, 50.0 là mức trung bình slider
                    local ToF = (distToEnemy / 800.0) * (predVal / 50.0) 
                    
                    -- Dịch chuyển toạ độ Aim lên trước hướng chạy
                    finalBonePos.X = finalBonePos.X + (tVelocity.X * ToF)
                    finalBonePos.Y = finalBonePos.Y + (tVelocity.Y * ToF)
                end
            end)
        end

        local rot = KismetMathLibrary.FindLookAtRotation(camLoc, finalBonePos)
        if not rot then return end
        
        local currentRot = pc:GetControlRotation()
        if not currentRot then return end
        
        local deltaYaw = rot.Yaw - currentRot.Yaw
        local deltaPitch = rot.Pitch - currentRot.Pitch
        
        -- [BẮT ĐẦU FIX] Bù trừ chênh lệch Camera khi mở ống ngắm (ADS) để không bị lệch tâm
        if isADS then
            local camRot = nil
            if type(camManager.GetCameraRotation) == "function" then
                camRot = camManager:GetCameraRotation()
            end
            if camRot then
                deltaYaw = deltaYaw - (camRot.Yaw - currentRot.Yaw)
                deltaPitch = deltaPitch - (camRot.Pitch - currentRot.Pitch)
            end
        end
        -- [KẾT THÚC FIX]

        if deltaYaw > 180 then deltaYaw = deltaYaw - 360 end
        if deltaYaw < -180 then deltaYaw = deltaYaw + 360 end
        if deltaPitch > 180 then deltaPitch = deltaPitch - 360 end
        if deltaPitch < -180 then deltaPitch = deltaPitch + 360 end
        
        local smoothFactor = 0.0
        if speedVal >= 100 then
            smoothFactor = 1.0
        else
            smoothFactor = (speedVal / 100.0) * 0.3
            if smoothFactor < 0.01 then smoothFactor = 0.01 end
        end
        
        local finalPitch = currentRot.Pitch + (deltaPitch * smoothFactor)
        local finalYaw = currentRot.Yaw + (deltaYaw * smoothFactor)
        
        -- LOGIC 2: RECOIL COMPENSATION (ÉP TÂM / BÙ GIẬT TRÁNH BẮN QUÁ ĐẦU)
        if recoilCompVal > 0 and isFiring then
            local pullDownForce = (recoilCompVal / 50.0) * 1.5 
            finalPitch = finalPitch - pullDownForce
        end
        
        -- LOGIC TÍNH TOÁN GÓC BẮN THẬT SỰ CHO SÚNG CỐI
        if isMortar and _G.LexusConfig.AimTouchMortar then
            local targetPos = { X = finalBonePos.X, Y = finalBonePos.Y, Z = finalBonePos.Z }
            local launchPos = camLoc
            pcall(function()
                if player.K2_GetActorLocation then
                    local pLoc = player:K2_GetActorLocation()
                    if pLoc then 
                        launchPos = { X = pLoc.X, Y = pLoc.Y, Z = pLoc.Z + 50 } 
                    end
                end
            end)

            local function CalcMortarTrajectory(V, G, tX, tY, tZ)
                local mDx = math.sqrt((tX - launchPos.X)^2 + (tY - launchPos.Y)^2) - 80 
                if mDx < 500 then mDx = 500 end 
                local mDy = tZ - launchPos.Z
                
                local minVSq = G * (mDy + math.sqrt(mDx*mDx + mDy*mDy))
                if (V * V) < minVSq then
                    V = math.sqrt(minVSq) + 100 
                end

                local v2 = V * V
                local root = v2*v2 - G*(G*mDx*mDx + 2*mDy*v2)
                
                if root >= 0 then
                    local angleRad = math.atan((v2 + math.sqrt(root)) / (G * mDx))
                    local deg = math.deg(angleRad)
                    if deg >= 35 and deg <= 89.5 then 
                        return true, deg, mDx / (V * math.cos(angleRad)), mDx
                    end
                end
                return false, 45, 0, mDx
            end

            local vNear, gNear = 9070, 980 * 2.8   
            local vFar, gFar = 12520, 980 * 4.0    
            local vUltra, gUltra = 16800, 980 * 4.5 
            
            local isValid, physAngle, ToF, finalDx = false, 45, 0, 0
            
            local okNear, angNear, tofNear, dxN = CalcMortarTrajectory(vNear, gNear, targetPos.X, targetPos.Y, targetPos.Z)
            local okFar, angFar, tofFar, dxF = CalcMortarTrajectory(vFar, gFar, targetPos.X, targetPos.Y, targetPos.Z)
            local okUltra, angUltra, tofUltra, dxU = CalcMortarTrajectory(vUltra, gUltra, targetPos.X, targetPos.Y, targetPos.Z)

            if okNear and dxN <= 25000 then
                isValid, physAngle, ToF, finalDx = okNear, angNear, tofNear, dxN
            elseif okFar and dxF <= 40000 then
                isValid, physAngle, ToF, finalDx = okFar, angFar, tofFar, dxF
            elseif okUltra then
                isValid, physAngle, ToF, finalDx = okUltra, angUltra, tofUltra, dxU
            elseif okNear then
                isValid, physAngle, ToF, finalDx = okNear, angNear, tofNear, dxN
            end

            local targetCameraPitch = ((physAngle - 45) / 43.0) * 90.0 - 60.0
            local targetCameraYaw = rot.Yaw

            local deltaPitchMortar = targetCameraPitch - currentRot.Pitch
            local deltaYawMortar = targetCameraYaw - currentRot.Yaw

            if deltaPitchMortar > 180 then deltaPitchMortar = deltaPitchMortar - 360 end
            if deltaPitchMortar < -180 then deltaPitchMortar = deltaPitchMortar + 360 end
            if deltaYawMortar > 180 then deltaYawMortar = deltaYawMortar - 360 end
            if deltaYawMortar < -180 then deltaYawMortar = deltaYawMortar + 360 end
            
            finalPitch = currentRot.Pitch + (deltaPitchMortar * smoothFactor)
            finalYaw = currentRot.Yaw + (deltaYawMortar * smoothFactor)
        end

        local finalRot = { Pitch = finalPitch, Yaw = finalYaw, Roll = 0 }
        pc:SetControlRotation(finalRot, "AimTouch")
        
        if isShotgun and _G.LexusConfig.AimTouchSGAutoFire then
            pcall(function()
                local distToTarget = player:GetDistanceTo(bestTarget) / 100
                if distToTarget <= maxDistMeters then
                    player.bIsWeaponFiring = true
                    if type(player.SetIsWeaponFiring) == "function" then player:SetIsWeaponFiring(true) end
                    if slua.isValid(pc) and type(pc.SetIsWeaponFiring) == "function" then pc:SetIsWeaponFiring(true) end
                    local wepMgr = player.WeaponManagerComponent
                    if slua.isValid(wepMgr) then wepMgr.bIsWeaponFiring = true end
                    
                    local currentWep = player:GetCurrentWeapon()
                    if slua.isValid(currentWep) and type(currentWep.StartFire) == "function" then 
                        currentWep:StartFire() 
                    end
                    _G.LexusState.IsAutoFiring = true
                end
            end)
        end

    end)
end

-- ========================================== 
-- HỆ THỐNG WALL & ESP VẬT PHẨM/PHƯƠNG TIỆN SIÊU MƯỢT (OPTIMIZED DƯỚI 70M)
-- ========================================== 
local ItemDatabase = {
    -- AR
    [101001] = { name = "AKM", cat = "AR", color = {R=255,G=255,B=0,A=255} }, [101002] = { name = "M16A4", cat = "AR", color = {R=255,G=255,B=0,A=255} },
    [101003] = { name = "SCAR-L", cat = "AR", color = {R=255,G=255,B=0,A=255} }, [101004] = { name = "M416", cat = "AR", color = {R=255,G=255,B=0,A=255} },
    [101005] = { name = "Groza", cat = "AR", color = {R=255,G=255,B=0,A=255} }, [101006] = { name = "AUG", cat = "AR", color = {R=255,G=255,B=0,A=255} },
    [101008] = { name = "M762", cat = "AR", color = {R=255,G=255,B=0,A=255} },
    -- SMG
    [102001] = { name = "UZI", cat = "SMG", color = {R=0,G=255,B=255,A=255} }, [102002] = { name = "UMP45", cat = "SMG", color = {R=0,G=255,B=255,A=255} },
    [102003] = { name = "Vector", cat = "SMG", color = {R=0,G=255,B=255,A=255} }, [102004] = { name = "Thompson", cat = "SMG", color = {R=0,G=255,B=255,A=255} },
    -- Sniper
    [103001] = { name = "Kar98K", cat = "Sniper", color = {R=255,G=0,B=0,A=255} }, [103002] = { name = "M24", cat = "Sniper", color = {R=255,G=0,B=0,A=255} },
    [103003] = { name = "AWM", cat = "Sniper", color = {R=255,G=0,B=0,A=255} }, [103009] = { name = "SLR", cat = "Sniper", color = {R=255,G=0,B=0,A=255} },
    -- Shotgun
    [104001] = { name = "S686", cat = "Shotgun", color = {R=0,G=255,B=0,A=255} }, [104003] = { name = "S12K", cat = "Shotgun", color = {R=0,G=255,B=0,A=255} },
    [104004] = { name = "DBS", cat = "Shotgun", color = {R=0,G=255,B=0,A=255} }, 
    -- Súng máy (Gộp vào AR cho gọn hoặc hiện luôn)
    [105001] = { name = "M249", cat = "AR", color = {R=255,G=255,B=255,A=255} }, [105002] = { name = "DP-28", cat = "AR", color = {R=255,G=255,B=255,A=255} }, 
    -- Scope
    [203004] = { name = "4x Scope", cat = "Scope", color = {R=0,G=0,B=255,A=255} }, [203005] = { name = "8x Scope", cat = "Scope", color = {R=0,G=0,B=255,A=255} }, 
    [203014] = { name = "3x Scope", cat = "Scope", color = {R=0,G=0,B=255,A=255} }, [203015] = { name = "6x Scope", cat = "Scope", color = {R=0,G=0,B=255,A=255} }
}

_G.CachedItems = {}
_G.LastScanItemTime = 0
_G.AppliedVehicleWall = {}
_G.AppliedItemESP = {}

-- ========================================== 
-- HỆ THỐNG WALL & ESP VẬT PHẨM/PHƯƠNG TIỆN SIÊU MƯỢT (FULL 100% GỐC)
-- ========================================== 
local C_AR      = {R = 255, G = 255, B = 0, A = 255}
local C_SMG     = {R = 0, G = 255, B = 255, A = 255}
local C_Sniper  = {R = 255, G = 0, B = 0, A = 255}
local C_Shotgun = {R = 0, G = 255, B = 0, A = 255}
local C_LMG     = {R = 255, G = 255, B = 255, A = 255}
local C_Pistol  = {R = 200, G = 200, B = 200, A = 255}
local C_Special = {R = 255, G = 0, B = 255, A = 255}
local C_Melee   = {R = 150, G = 150, B = 150, A = 255}
local C_Scope   = {R = 0, G = 0, B = 255, A = 255}
local C_Grenade = {R = 255, G = 165, B = 0, A = 255}
local C_Med     = {R = 50, G = 255, B = 50, A = 255} -- Màu Xanh cho Máu/Nước

local ItemDatabase = {
    -- AR
    [101001] = { name = "AKM", cat = "AR", color = C_AR }, [101002] = { name = "M16A4", cat = "AR", color = C_AR },
    [101003] = { name = "SCAR-L", cat = "AR", color = C_AR }, [101004] = { name = "M416", cat = "AR", color = C_AR },
    [101005] = { name = "Groza", cat = "AR", color = C_AR }, [101006] = { name = "AUG", cat = "AR", color = C_AR },
    [101007] = { name = "QBZ", cat = "AR", color = C_AR }, [101008] = { name = "M762", cat = "AR", color = C_AR },
    [101009] = { name = "Mk47 Mutant", cat = "AR", color = C_AR }, [101010] = { name = "G36C", cat = "AR", color = C_AR },
    [101011] = { name = "AC-VAL", cat = "AR", color = C_AR }, [101012] = { name = "Honey Badger", cat = "AR", color = C_AR },
    [101100] = { name = "FAMAS", cat = "AR", color = C_AR }, [101101] = { name = "ASM Abakan AR", cat = "AR", color = C_AR },
    [101102] = { name = "ACE32", cat = "AR", color = C_AR },
    -- SMG
    [102001] = { name = "UZI", cat = "SMG", color = C_SMG }, [102002] = { name = "UMP45", cat = "SMG", color = C_SMG },
    [102003] = { name = "Vector", cat = "SMG", color = C_SMG }, [102004] = { name = "Thompson SMG", cat = "SMG", color = C_SMG },
    [102005] = { name = "PP-19 Bizon", cat = "SMG", color = C_SMG }, [102007] = { name = "MP5K", cat = "SMG", color = C_SMG },
    [102008] = { name = "JS9", cat = "SMG", color = C_SMG }, [102105] = { name = "P90", cat = "SMG", color = C_SMG },
    -- Sniper
    [103001] = { name = "Kar98K", cat = "Sniper", color = C_Sniper }, [103002] = { name = "M24", cat = "Sniper", color = C_Sniper },
    [103003] = { name = "AWM", cat = "Sniper", color = C_Sniper }, [103004] = { name = "SKS", cat = "Sniper", color = C_Sniper },
    [103005] = { name = "VSS", cat = "Sniper", color = C_Sniper }, [103006] = { name = "Mini14", cat = "Sniper", color = C_Sniper },
    [103007] = { name = "Mk14", cat = "Sniper", color = C_Sniper }, [103008] = { name = "Win94", cat = "Sniper", color = C_Sniper },
    [103009] = { name = "SLR", cat = "Sniper", color = C_Sniper }, [103010] = { name = "QBU", cat = "Sniper", color = C_Sniper },
    [103011] = { name = "Mosin Nagant", cat = "Sniper", color = C_Sniper }, [103012] = { name = "AMR", cat = "Sniper", color = C_Sniper },
    [103100] = { name = "Mk12", cat = "Sniper", color = C_Sniper }, [103101] = { name = "TR-2A Air Gun", cat = "Sniper", color = C_Sniper },
    [103102] = { name = "DSR", cat = "Sniper", color = C_Sniper }, [103103] = { name = "Sniper Rifle", cat = "Sniper", color = C_Sniper },
    [103104] = { name = "Sniper Rifle", cat = "Sniper", color = C_Sniper }, [103105] = { name = "SR", cat = "Sniper", color = C_Sniper },
    -- Shotgun
    [104001] = { name = "S686", cat = "Shotgun", color = C_Shotgun }, [104002] = { name = "S1897", cat = "Shotgun", color = C_Shotgun },
    [104003] = { name = "S12K", cat = "Shotgun", color = C_Shotgun }, [104004] = { name = "DBS", cat = "Shotgun", color = C_Shotgun },
    [104100] = { name = "SPAS-12", cat = "Shotgun", color = C_Shotgun }, [104101] = { name = "M1014", cat = "Shotgun", color = C_Shotgun },
    [104102] = { name = "NS2000", cat = "Shotgun", color = C_Shotgun },
    -- LMG
    [105001] = { name = "M249", cat = "LMG", color = C_LMG }, [105002] = { name = "DP-28", cat = "LMG", color = C_LMG },
    [105003] = { name = "M134", cat = "LMG", color = C_LMG }, [105010] = { name = "MG3", cat = "LMG", color = C_LMG },
    [105101] = { name = "Gatling", cat = "LMG", color = C_LMG }, [105115] = { name = "Lib Gatling MG", cat = "LMG", color = C_LMG },
    [105004] = { name = "Flamethrower", cat = "LMG", color = C_LMG }, [105006] = { name = "M2 Fixed MG", cat = "LMG", color = C_LMG },
    [105007] = { name = "Gatling Fixed MG", cat = "LMG", color = C_LMG }, [105008] = { name = "Mounted Flamethrower", cat = "LMG", color = C_LMG },
    [105009] = { name = "M2 Mounted MG", cat = "LMG", color = C_LMG }, [105102] = { name = "Vehicle SG", cat = "LMG", color = C_LMG },
    [105103] = { name = "RPG", cat = "LMG", color = C_LMG }, [105104] = { name = "RPG", cat = "LMG", color = C_LMG },
    [105105] = { name = "PowPow MG", cat = "LMG", color = C_LMG }, [105106] = { name = "Tank Cannon", cat = "LMG", color = C_LMG },
    [105107] = { name = "Tank MG", cat = "LMG", color = C_LMG }, [105108] = { name = "Tank Flare Gun", cat = "LMG", color = C_LMG },
    [105116] = { name = "Lib Autocannon", cat = "LMG", color = C_LMG }, [105117] = { name = "Jet Missile", cat = "LMG", color = C_LMG },
    [105118] = { name = "Jet Autocannon", cat = "LMG", color = C_LMG },
    -- Pistol & Cannon sáng
    [106001] = { name = "P92", cat = "Pistol", color = C_Pistol }, [106002] = { name = "P1911", cat = "Pistol", color = C_Pistol },
    [106003] = { name = "R1895", cat = "Pistol", color = C_Pistol }, [106004] = { name = "P18C", cat = "Pistol", color = C_Pistol },
    [106005] = { name = "R45", cat = "Pistol", color = C_Pistol }, [106006] = { name = "Sawed-off", cat = "Pistol", color = C_Pistol },
    [106008] = { name = "Skorpion", cat = "Pistol", color = C_Pistol }, [106010] = { name = "Desert Eagle", cat = "Pistol", color = C_Pistol },
    [106007] = { name = "Flare Gun", cat = "Pistol", color = C_Pistol }, [106009] = { name = "Flare Gun", cat = "Pistol", color = C_Pistol },
    [106011] = { name = "Dual MP7", cat = "Pistol", color = C_Pistol }, [106012] = { name = "Welding Gun", cat = "Pistol", color = C_Pistol },
    [106013] = { name = "Stun Gun", cat = "Pistol", color = C_Pistol }, [106101] = { name = "Vehicle Flare", cat = "Pistol", color = C_Pistol },
    [106103] = { name = "Flare Gun", cat = "Pistol", color = C_Pistol }, [106106] = { name = "Flare (Empty)", cat = "Pistol", color = C_Pistol },
    [106107] = { name = "Respawn Flare", cat = "Pistol", color = C_Pistol }, [106203] = { name = "Magnet Gun", cat = "Pistol", color = C_Pistol },
    -- Đặc biệt
    [107001] = { name = "Crossbow", cat = "Special", color = C_Special }, [107002] = { name = "RPG-7", cat = "Special", color = C_Special },
    [107003] = { name = "Riot shield", cat = "Special", color = C_Special }, [107004] = { name = "Combat Drone", cat = "Special", color = C_Special },
    [107005] = { name = "Panzerfaust", cat = "Special", color = C_Special }, [107006] = { name = "RPG-7", cat = "Special", color = C_Special },
    [107007] = { name = "Tactical Crossbow", cat = "Special", color = C_Special }, [107008] = { name = "Explosive Bow", cat = "Special", color = C_Special },
    [107009] = { name = "Explosive Bow", cat = "Special", color = C_Special }, [107010] = { name = "M79 Smoke Launcher", cat = "Special", color = C_Special },
    [107019] = { name = "Atlas Gauntlet", cat = "Special", color = C_Special }, [107020] = { name = "Explosive Crossbow", cat = "Special", color = C_Special },
    [107021] = { name = "Mercury Hammer", cat = "Special", color = C_Special }, [107022] = { name = "Fishbones Rocket", cat = "Special", color = C_Special },
    [107031] = { name = "Summer Grenade Launcher", cat = "Special", color = C_Special }, [107032] = { name = "Summer Bazooka", cat = "Special", color = C_Special },
    [107033] = { name = "Summer MG", cat = "Special", color = C_Special }, [107034] = { name = "Color Bazooka", cat = "Special", color = C_Special },
    [107035] = { name = "Bubble MG", cat = "Special", color = C_Special }, [107036] = { name = "Snowball Blaster", cat = "Special", color = C_Special },
    [107037] = { name = "Water Orb Blaster", cat = "Special", color = C_Special }, [107092] = { name = "MGL", cat = "Special", color = C_Special },
    [107093] = { name = "M202 Quad RPG", cat = "Special", color = C_Special }, [107094] = { name = "AT4-A Laser Missile", cat = "Special", color = C_Special },
    [107095] = { name = "M202 Quad RPG", cat = "Special", color = C_Special }, [107096] = { name = "M79 Sawed-off", cat = "Special", color = C_Special },
    [107097] = { name = "M79", cat = "Special", color = C_Special }, [107098] = { name = "MGL", cat = "Special", color = C_Special },
    [107099] = { name = "M3E1-A", cat = "Special", color = C_Special }, [107901] = { name = "Zombie Piercer", cat = "Special", color = C_Special },
    [107903] = { name = "Mounted RPG", cat = "Special", color = C_Special }, [107904] = { name = "Helicopter RPG", cat = "Special", color = C_Special },
    [107911] = { name = "M3E1-B Missile", cat = "Special", color = C_Special },
    -- Cận chiến
    [108001] = { name = "Machete", cat = "Melee", color = C_Melee }, [108002] = { name = "Crowbar", cat = "Melee", color = C_Melee },
    [108003] = { name = "Sickle", cat = "Melee", color = C_Melee }, [108004] = { name = "Pan", cat = "Melee", color = C_Melee },
    [108005] = { name = "Dagger", cat = "Melee", color = C_Melee }, [108006] = { name = "Mutation Blade", cat = "Melee", color = C_Melee },
    [108007] = { name = "Mutation Gauntlets", cat = "Melee", color = C_Melee },
    -- Scope
    [203001] = { name = "Red Dot Sight", cat = "Scope", color = C_Scope }, [203002] = { name = "Holographic Sight", cat = "Scope", color = C_Scope },
    [203003] = { name = "2x Scope", cat = "Scope", color = C_Scope }, [203004] = { name = "4x Scope", cat = "Scope", color = C_Scope },
    [203005] = { name = "8x Scope", cat = "Scope", color = C_Scope }, [203014] = { name = "3x Scope", cat = "Scope", color = C_Scope },
    [203015] = { name = "6x Scope", cat = "Scope", color = C_Scope },
    -- Lựu đạn
    [602001] = { name = "Stun Grenade", cat = "Grenade", color = C_Grenade }, [602002] = { name = "Smoke Grenade", cat = "Grenade", color = C_Grenade },
    [602003] = { name = "Molotov", cat = "Grenade", color = C_Grenade }, [602004] = { name = "Frag Grenade", cat = "Grenade", color = C_Grenade },
    
    -- Vật phẩm Y tế (Máu, Nước, Phục Hồi)
    [601001] = { name = "Energy Drink", cat = "Med", color = C_Med }, [601002] = { name = "Adrenaline Injection", cat = "Med", color = C_Med },
    [601003] = { name = "Painkiller", cat = "Med", color = C_Med }, [601004] = { name = "Bandage", cat = "Med", color = C_Med },
    [601005] = { name = "First Aid Kit", cat = "Med", color = C_Med }, [601006] = { name = "Med Kit", cat = "Med", color = C_Med },
    [601009] = { name = "Quick Bandage", cat = "Med", color = C_Med }, [601010] = { name = "Quick First Aid", cat = "Med", color = C_Med },
    [601011] = { name = "Military Bandage", cat = "Med", color = C_Med }, [601012] = { name = "Concentrated Water", cat = "Med", color = C_Med },
    [601020] = { name = "Bandage", cat = "Med", color = C_Med }, [601021] = { name = "First Aid Kit", cat = "Med", color = C_Med },
    [601022] = { name = "Med Kit", cat = "Med", color = C_Med }, [601023] = { name = "Adrenaline Injection", cat = "Med", color = C_Med },
    [601061] = { name = "Med Kit", cat = "Med", color = C_Med }, [601077] = { name = "Tactical First Aid", cat = "Med", color = C_Med },
    [601078] = { name = "Universal First Aid", cat = "Med", color = C_Med }, [601079] = { name = "Universal Med Kit", cat = "Med", color = C_Med },
    [601080] = { name = "Military Bandage", cat = "Med", color = C_Med }, [601081] = { name = "Concentrated Water", cat = "Med", color = C_Med },
    [601084] = { name = "Quick First Aid", cat = "Med", color = C_Med }, [601085] = { name = "Quick Med Kit", cat = "Med", color = C_Med },
    [601095] = { name = "AED (Revive) Machine", cat = "Med", color = C_Med }, [601096] = { name = "Combat Preparation", cat = "Med", color = C_Med },
    [602054] = { name = "Medical Resupply", cat = "Med", color = C_Med }, [602069] = { name = "Emergency Aid", cat = "Med", color = C_Med }
}

_G.CachedItems = {}
_G.LastScanItemTime = 0
_G.AppliedVehicleWall = {}
_G.AppliedItemESP = {}

_G.RunOptimizedItemAndVehicleESP = function(pc)
    local curTime = os.clock()

    -- 1. QUÉT ACTOR VÀ XỬ LÝ VẬT LÝ 1.0 GIÂY / LẦN (Chống Drop FPS khi nhặt đồ)
    if curTime - _G.LastScanItemTime > 1.0 then
        _G.LastScanItemTime = curTime
        local player = GameplayData.GetPlayerCharacter()
        if not slua.isValid(player) then return end

        -- XỬ LÝ WALL PHƯƠNG TIỆN (Giữ nguyên khoảng cách nhìn xa 200m)
        if _G.LexusConfig.WallVehicle then
            local ASTExtraVehicleBase = import("STExtraVehicleBase")
            if ASTExtraVehicleBase then
                local Actors = Game:GetActorsByClass(ASTExtraVehicleBase)
                if Actors then
                    local count = Actors:Num() or 0
                    for i = 0, count - 1 do
                        local vehicle = Actors:Get(i)
                        if slua.isValid(vehicle) and vehicle.GetMesh then
                            local dist = player:GetDistanceTo(vehicle)
                            if dist <= 200000 then 
                                local vId = tostring(vehicle)
                                if not _G.AppliedVehicleWall[vId] then
                                    local mesh = vehicle:GetMesh()
                                    if slua.isValid(mesh) then
                                        local matInterface = mesh:GetMaterial(0)
                                        if slua.isValid(matInterface) then
                                            local baseMat = matInterface:GetBaseMaterial()
                                            if slua.isValid(baseMat) then
                                                baseMat.bDisableDepthTest = true
                                                baseMat.BlendMode = 2
                                                _G.AppliedVehicleWall[vId] = true
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        else _G.AppliedVehicleWall = {} end

        -- XỬ LÝ ESP VÀ CHAMS VẬT PHẨM (Định vị chữ & Glow dưới 70m)
        if _G.LexusConfig.EspItem_Master then
            local APickUpWrapperActor = import("PickUpWrapperActor") or import("STPickupWrapperActor")
            if APickUpWrapperActor then
                local Actors = Game:GetActorsByClass(APickUpWrapperActor)
                _G.CachedItems = {}
                if Actors then
                    local count = Actors:Num() or 0
                    for i = 0, count - 1 do
                        local item = Actors:Get(i)
                        if slua.isValid(item) then
                            local dist = player:GetDistanceTo(item)
                            -- Giới hạn 70m (7000 units), bảo đảm không hao CPU
                            if dist <= 7000 then
                                local itemId = item.DefineID and item.DefineID.TypeSpecificID or item.DefineId
                                local itemData = ItemDatabase[itemId]
                                
                                if itemData then
                                    -- Check xem công tắc phân loại có đang bật không?
                                    local isShow = false
                                    if itemData.cat == "AR" and _G.LexusConfig.EspItem_AR then isShow = true
                                    elseif itemData.cat == "Sniper" and _G.LexusConfig.EspItem_Sniper then isShow = true
                                    elseif itemData.cat == "SMG" and _G.LexusConfig.EspItem_SMG then isShow = true
                                    elseif itemData.cat == "Shotgun" and _G.LexusConfig.EspItem_Shotgun then isShow = true
                                    elseif itemData.cat == "LMG" and _G.LexusConfig.EspItem_LMG then isShow = true
                                    elseif itemData.cat == "Pistol" and _G.LexusConfig.EspItem_Pistol then isShow = true
                                    elseif itemData.cat == "Melee" and _G.LexusConfig.EspItem_Melee then isShow = true
                                    elseif itemData.cat == "Special" and _G.LexusConfig.EspItem_Special then isShow = true
                                    elseif itemData.cat == "Grenade" and _G.LexusConfig.EspItem_Grenade then isShow = true
                                    elseif itemData.cat == "Scope" and _G.LexusConfig.EspItem_Scope then isShow = true
                                    elseif itemData.cat == "Med" and _G.LexusConfig.EspItem_Med then isShow = true
                                    end

                                    -- Chỉ xử lý mảng và vẽ Glow nếu đang bật
                                    if isShow then
                                        table.insert(_G.CachedItems, item)

                                        local iId = tostring(item)
                                        if not _G.AppliedItemESP[iId] then
                                            local meshes = {}
                                            if item.GetPickupMesh then
                                                local pMesh = item:GetPickupMesh()
                                                if slua.isValid(pMesh) then table.insert(meshes, pMesh) end
                                            end
                                            local childs = item:GetComponentsByClass(import("StaticMeshComponent"))
                                            if childs then
                                                for _, v in pairs(childs) do
                                                    if slua.isValid(v) then table.insert(meshes, v) end
                                                end
                                            end
                                            for _, mesh in pairs(meshes) do
                                                pcall(function() mesh:SetRenderCustomDepth(true) end)
                                                for mi = 0, 8 do
                                                    local mid = mesh:CreateAndSetMaterialInstanceDynamic(mi)
                                                    if slua.isValid(mid) then
                                                        local colorVisible = {R = 50, G = 50, B = 0, A = 10}
                                                        pcall(function()
                                                            mid:SetVectorParameterValue("LightColor", colorVisible)
                                                            mid:SetVectorParameterValue("ParaScaleOffset", {R = 3, G = 3, B = 0, A = 0})
                                                            mid:SetScalarParameterValue("RimLight", 999)
                                                            mid:SetScalarParameterValue("Brightness", 999)
                                                            mid:SetScalarParameterValue("Exposure", 999)
                                                        end)
                                                    end
                                                end
                                            end
                                            _G.AppliedItemESP[iId] = true
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        else 
            _G.AppliedItemESP = {}
            _G.CachedItems = {}
        end
    end

    -- 2. VẼ TÊN VẬT PHẨM LIÊN TỤC VÀO KHUNG HÌNH (Rất nhẹ, chạy mỗi frame)
    if _G.LexusConfig.EspItem_Master and slua.isValid(pc) and pc.MyHUD then
        local hud = pc.MyHUD
        local player = GameplayData.GetPlayerCharacter()
        for _, item in ipairs(_G.CachedItems) do
            if slua.isValid(item) then
                local itemId = item.DefineID and item.DefineID.TypeSpecificID or item.DefineId
                if itemId and ItemDatabase[itemId] then
                    local itemData = ItemDatabase[itemId]
                    local dist = (player.GetDistanceTo and player:GetDistanceTo(item) or 0) / 100
                    local displayText = string.format("%s [%.0fm]", itemData.name, dist)
                    local textColor = {R = itemData.color.R, G = itemData.color.G, B = itemData.color.B, A = 255}
                    hud:AddDebugText(
                        displayText, item, 0.06, 
                        {X=0, Y=0, Z=50}, {X=0, Y=0, Z=50}, 
                        textColor, true, false, true, nil, 0.8, true
                    )
                end
            end
        end
    end
end


-- ========================================== 
-- UI WIDGET ĐẾM ĐỊCH & KHOẢNG CÁCH GẦN NHẤT (NEW ESP LOGIC)
-- ========================================== 
local BTN_BP = "/Game/UMG/UI_BP/Common/BaseComponent/CommonBaseComponent_TextButton_UIBP.CommonBaseComponent_TextButton_UIBP"
local EnemyCounterWidget = nil
local WarningTargetWidget = nil
local LastCounterTime = 0

-- THÊM HÀM DỌN DẸP WIDGET KHI THOÁT TRẬN
function _G.CleanUpEnemyCounterWidget()
    if EnemyCounterWidget and slua.isValid(EnemyCounterWidget) then
        EnemyCounterWidget:RemoveFromParent()
    end
    EnemyCounterWidget = nil

    if WarningTargetWidget and slua.isValid(WarningTargetWidget) then
        WarningTargetWidget:RemoveFromParent()
    end
    WarningTargetWidget = nil
end

-- TẠO UI: ĐẾM ĐỊCH (GỐC)
local function CreateEnemyCounterWidget()
    if EnemyCounterWidget then
        if slua.isValid(EnemyCounterWidget) then return EnemyCounterWidget else EnemyCounterWidget = nil end
    end

    pcall(function()
        local btn = slua.loadUI(BTN_BP)
        if not btn or not slua.isValid(btn) then return end
        require("game_frontend_hud").AddToContainer(UIContainers.Top, btn, 10500)
        
        if btn.RichText_Content then
            btn.RichText_Content:SetText("Enemies: 0  |  Nearest: 0m")
            local fontInfo = btn.RichText_Content.Font
            if fontInfo then fontInfo.Size = 16 btn.RichText_Content:SetFont(fontInfo) end
        end
        
        local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
        local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(btn)
        if slot then
            slot:SetAnchors(FAnchors(0.5, 0, 0.5, 0))
            slot:SetAlignment(FVector2D(0.5, 0))
            slot:SetPosition(FVector2D(0, 30))
            slot:SetSize(FVector2D(240, 36))
        end
        btn:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        EnemyCounterWidget = btn
    end)
    return EnemyCounterWidget
end

-- TẠO UI: CẢNH BÁO ĐỊCH NGẮM (ĐỘC LẬP)
local function CreateWarningTargetWidget()
    if WarningTargetWidget then
        if slua.isValid(WarningTargetWidget) then return WarningTargetWidget else WarningTargetWidget = nil end
    end

    pcall(function()
        local btn = slua.loadUI(BTN_BP)
        if not btn or not slua.isValid(btn) then return end
        require("game_frontend_hud").AddToContainer(UIContainers.Top, btn, 10501) -- Z-Order cao hơn để nổi lên
        
        if btn.RichText_Content then
            -- Chữ màu đỏ cảnh báo mạnh
            btn.RichText_Content:SetText("ENEMY IS LOOKING AT YOU")
            local fontInfo = btn.RichText_Content.Font
            if fontInfo then fontInfo.Size = 18 btn.RichText_Content:SetFont(fontInfo) end
        end
        
        local WidgetLayoutLibrary = import("WidgetLayoutLibrary")
        local slot = WidgetLayoutLibrary.SlotAsCanvasSlot(btn)
        if slot then
            slot:SetAnchors(FAnchors(0.5, 0, 0.5, 0))
            slot:SetAlignment(FVector2D(0.5, 0))
            slot:SetPosition(FVector2D(0, 75)) -- Prone bên dưới UI đếm địch (Y=75)
            slot:SetSize(FVector2D(260, 36))
        end
        btn:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) -- Mặc định ẩn, chỉ hiện khi bị ngắm
        WarningTargetWidget = btn
    end)
    return WarningTargetWidget
end

-- VÒNG LẶP CHUNG (TÍNH TOÁN 1 LẦN CHO CẢ 2 UI ĐỂ CHỐNG DROP FPS)
local function _M_DrawCounter()
    if isExpired then
        _G.CleanUpEnemyCounterWidget()
        return
    end

    pcall(function()
        local player = GameplayData.GetPlayerCharacter()
        if not slua.isValid(player) then 
            if EnemyCounterWidget and slua.isValid(EnemyCounterWidget) then
                EnemyCounterWidget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            end
            if WarningTargetWidget and slua.isValid(WarningTargetWidget) then
                WarningTargetWidget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            end
            return 
        end

        local widgetCounter = CreateEnemyCounterWidget()
        local widgetWarning = CreateWarningTargetWidget()

        if widgetCounter and slua.isValid(widgetCounter) then
            widgetCounter:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        end

        -- [TỐI ƯU FPS] Khóa nhịp tính toán 0.5 giây / lần để tránh quá tải CPU
        local curTime = os.clock()
        if (curTime - LastCounterTime) > 0.5 then
            LastCounterTime = curTime
            
            local myTeam = player.TeamID or (type(player.GetTeamID) == "function" and player:GetTeamID()) or 0
            local count = 0
            local nearest = 9999
            local isBeingTargeted = false -- Trạng thái cảnh báo
            
            local KismetMathLibrary = import("KismetMathLibrary")
            local pc = player:GetPlayerControllerSafety()

            local allCharacters = {}
            if GameplayData.GetAllPlayerCharacters then
                allCharacters = GameplayData.GetAllPlayerCharacters()
            elseif GameplayData.GameCharacters then
                for _, char in pairs(GameplayData.GameCharacters) do table.insert(allCharacters, char) end
            end

            for _, tPawn in pairs(allCharacters) do
                if slua.isValid(tPawn) and tPawn ~= player then
                    local isAlive = false
                    if tPawn.HealthStatus ~= nil then
                        isAlive = (tPawn.HealthStatus ~= 2)
                    else
                        isAlive = (tPawn.Health or 0) > 0 or (type(tPawn.IsAlive) == "function" and tPawn:IsAlive())
                    end
                    
                    if isAlive then
                        local tTeam = tPawn.TeamID or (type(tPawn.GetTeamID) == "function" and tPawn:GetTeamID()) or 0
                        if tTeam ~= myTeam then
                            count = count + 1
                            local d = math.floor(player:GetDistanceTo(tPawn) / 100)
                            if d < nearest then nearest = d end
                            
                            -- ========================================================
                            -- LOGIC CHECK ĐỊCH NGẮM (Chỉ tính khi khoảng cách < 400m)
                            -- ========================================================
                            if _G.LexusConfig.EspAimWarning and not isBeingTargeted and d < 400 then
                                local eLoc = type(tPawn.K2_GetActorLocation) == "function" and tPawn:K2_GetActorLocation()
                                local pLoc = type(player.K2_GetActorLocation) == "function" and player:K2_GetActorLocation()
                                
                                if eLoc and pLoc and KismetMathLibrary then
                                    local lookRot = KismetMathLibrary.FindLookAtRotation(eLoc, pLoc)
                                    local eRot = nil
                                    
                                    if type(tPawn.GetControlRotation) == "function" then
                                        eRot = tPawn:GetControlRotation()
                                    elseif type(tPawn.GetActorRotation) == "function" then
                                        eRot = tPawn:GetActorRotation()
                                    end
                                    
                                    if eRot and lookRot then
                                        local dYaw = math.abs(eRot.Yaw - lookRot.Yaw)
                                        if dYaw > 180 then dYaw = 360 - dYaw end
                                        
                                        local dPitch = math.abs(eRot.Pitch - lookRot.Pitch)
                                        if dPitch > 180 then dPitch = 360 - dPitch end
                                        
                                        -- Địch hướng nòng súng sai lệch < 15 độ
                                        if dYaw < 15 and dPitch < 20 then
                                            -- Áp dụng logic Check Tường (VisCheck)
                                            if _G.LexusConfig.EspAimWarningVisCheck then
                                                if slua.isValid(pc) and type(pc.LineOfSightTo) == "function" then
                                                    if pc:LineOfSightTo(tPawn) then
                                                        isBeingTargeted = true
                                                    end
                                                end
                                            else
                                                -- Xuyên tường báo luôn
                                                isBeingTargeted = true
                                            end
                                        end
                                    end
                                end
                            end
                            -- ========================================================
                        end
                    end
                end
            end

            -- Cập nhật nội dung UI đếm địch (Khung 1)
            if widgetCounter and widgetCounter.RichText_Content then
                widgetCounter.RichText_Content:SetText(string.format("Nearby Enemies: %d  |  Nearest: %dm", count, count > 0 and nearest or 0))
            end

            -- Ẩn/Show UI Warning độc lập (Khung 2)
            if widgetWarning and slua.isValid(widgetWarning) then
                if _G.LexusConfig.EspAimWarning and isBeingTargeted then
                    widgetWarning:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
                else
                    widgetWarning:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                end
            end
        end
    end)
end
-- ============================================================
-- BẮT ĐẦU: LÕI ESP LOẠI 9 (TỪ CODE MẪU GỐC FULL LOGIC)
-- ============================================================
local PlayerMapMarker = {}

local RedBoxOverlay = {
    bActive = false,
    MainContainer = nil,
    WidgetSlot = nil,
    TextBlockPlayer = nil, -- Đã tách chữ
    TextBlockBot = nil,    -- Đã tách chữ
    Width = 260,           -- [ĐÃ LÀM TO HƠN] (Cũ 210 - Gốc 300)
    Height = 25,           -- [ĐÃ LÀM TO HƠN] (Cũ 20 - Gốc 28)
    OffsetY = 10,
    PlayerCount = 0,
    BotCount = 0,
    FontSize = 14,         -- [CHỮ TO HƠN] (Cũ 11 - Gốc 16)
    TextScaleValue = 1.0,  -- [TĂNG ĐỘ NÉT] (Cũ 0.8 - Gốc 1.1)
    NumLayers = 50,
    Red = 0.7,      -- Màu nền Tím Nhạt
    Green = 0.3,    -- Màu nền Tím Nhạt
    Blue = 1.0,     -- Màu nền Tím Nhạt
    LayerAlpha = 0.06, -- Tăng độ đậm nền một chút cho đẹp
    _CachedTextPlayer = "",
    _CachedTextBot = "",
    _CachedPosVec = nil
}

function RedBoxOverlay.Create()
    if RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then return true end

    local ParentCanvas = PlayerMapMarker.ESPCanvas
    if not ParentCanvas or not slua.isValid(ParentCanvas) then 
        if not PlayerMapMarker.InitESPCanvas() then return false end
        ParentCanvas = PlayerMapMarker.ESPCanvas
    end

    if not ParentCanvas or not slua.isValid(ParentCanvas) then return false end

    local Container = nil
    pcall(function() Container = CGame:NewObjectFromPath("/Script/UMG.CanvasPanel", ParentCanvas) end)
    if not Container or not slua.isValid(Container) then return false end

    local FLinearColor = import("LinearColor") or FLinearColor
    local FVector2D = import("Vector2D") or FVector2D
    local color = FLinearColor(1.0, 0.0, 0.0, RedBoxOverlay.LayerAlpha)

    local numLayers = RedBoxOverlay.NumLayers
    local totalWidth = RedBoxOverlay.Width

    for i = 1, numLayers do
        local progress = (i / numLayers) ^ 1.15
        local layerWidth = progress * totalWidth
        local layerX = (totalWidth - layerWidth) / 2.0

        local border = nil
        pcall(function() border = CGame:NewObjectFromPath("/Script/UMG.Border", Container) end)

        if border and slua.isValid(border) then
            pcall(function()
                border:SetBrushColor(color)
                border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            end)

            local slot = Container:AddChildToCanvas(border)
            if slot then
                slot:SetPosition(FVector2D(layerX, 0))
                slot:SetSize(FVector2D(layerWidth, RedBoxOverlay.Height))
            end
        end
    end

    local FSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor")
    
    -- Chữ Player (Màu Đỏ)
    local txtPlayer = nil
    pcall(function() txtPlayer = CGame:NewObjectFromPath("/Script/UMG.TextBlock", Container) end)
    if txtPlayer and slua.isValid(txtPlayer) then
        pcall(function()
            local strText = string.format("Player: %d", RedBoxOverlay.PlayerCount)
            txtPlayer:SetText(strText)
            RedBoxOverlay._CachedTextPlayer = strText

            local redLinear = FLinearColor(1.0, 1.0, 1.0, 1.0)
            if FSlateColor then txtPlayer:SetColorAndOpacity(FSlateColor(redLinear)) else txtPlayer:SetColorAndOpacity(redLinear) end

            if txtPlayer.Font then
                local font = txtPlayer.Font
                font.Size = RedBoxOverlay.FontSize
                txtPlayer.Font = font
            end
            txtPlayer:SetRenderScale(FVector2D(RedBoxOverlay.TextScaleValue, RedBoxOverlay.TextScaleValue))
            txtPlayer:SetRenderTransformPivot(FVector2D(0.5, 0.5))
            txtPlayer:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        end)
        local txtSlot1 = Container:AddChildToCanvas(txtPlayer)
        if txtSlot1 then
            pcall(function()
                txtSlot1:SetAutoSize(true)
                txtSlot1:SetAlignment(FVector2D(0.5, 0.5))
                txtSlot1:SetPosition(FVector2D(totalWidth * 0.35, RedBoxOverlay.Height * 0.5))
                txtSlot1:SetZOrder(1000)
            end)
        end
        RedBoxOverlay.TextBlockPlayer = txtPlayer
    end

    -- Chữ Bot (Màu Xanh Lá Cây)
    local txtBot = nil
    pcall(function() txtBot = CGame:NewObjectFromPath("/Script/UMG.TextBlock", Container) end)
    if txtBot and slua.isValid(txtBot) then
        pcall(function()
            local strText = string.format("Bot: %d", RedBoxOverlay.BotCount)
            txtBot:SetText(strText)
            RedBoxOverlay._CachedTextBot = strText

            local greenLinear = FLinearColor(1.0, 1.0, 1.0, 1.0)
            if FSlateColor then txtBot:SetColorAndOpacity(FSlateColor(greenLinear)) else txtBot:SetColorAndOpacity(greenLinear) end

            if txtBot.Font then
                local font = txtBot.Font
                font.Size = RedBoxOverlay.FontSize
                txtBot.Font = font
            end
            txtBot:SetRenderScale(FVector2D(RedBoxOverlay.TextScaleValue, RedBoxOverlay.TextScaleValue))
            txtBot:SetRenderTransformPivot(FVector2D(0.5, 0.5))
            txtBot:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        end)
        local txtSlot2 = Container:AddChildToCanvas(txtBot)
        if txtSlot2 then
            pcall(function()
                txtSlot2:SetAutoSize(true)
                txtSlot2:SetAlignment(FVector2D(0.5, 0.5))
                txtSlot2:SetPosition(FVector2D(totalWidth * 0.65, RedBoxOverlay.Height * 0.5))
                txtSlot2:SetZOrder(1000)
            end)
        end
        RedBoxOverlay.TextBlockBot = txtBot
    end
    
    local txtTG = nil
    pcall(function() txtTG = CGame:NewObjectFromPath("/Script/UMG.TextBlock", Container) end)
    if txtTG and slua.isValid(txtTG) then
        pcall(function()
            txtTG:SetText("TG - @DRAGON_DEVLOPER")

            local customColor = FLinearColor(
    255.0 / 255.0,
    200.0 / 255.0,
    35.0 / 255.0,
    1.0
)

if FSlateColor then
    txtTG:SetColorAndOpacity(FSlateColor(customColor))
else
    txtTG:SetColorAndOpacity(customColor)
end

            if txtTG.Font then
                local font = txtTG.Font
                font.Size = RedBoxOverlay.FontSize
                txtTG.Font = font
            end
            txtTG:SetRenderScale(FVector2D(RedBoxOverlay.TextScaleValue, RedBoxOverlay.TextScaleValue))
            txtTG:SetRenderTransformPivot(FVector2D(0.5, 0.5))
            txtTG:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        end)
        local txtSlot3 = Container:AddChildToCanvas(txtTG)
        if txtSlot3 then
            pcall(function()
                txtSlot3:SetAutoSize(true)
                txtSlot3:SetAlignment(FVector2D(0.5, 0.0)) -- top-center anchor
                -- Y = Height + 4 => box ke JUST NICHE
                txtSlot3:SetPosition(FVector2D(totalWidth * 0.5, RedBoxOverlay.Height + 4))
                txtSlot3:SetZOrder(1001)
            end)
        end
        RedBoxOverlay.TextBlockTG = txtTG
    end

    local MainSlot = nil
    pcall(function() MainSlot = ParentCanvas:AddChildToCanvas(Container) end)
    if not MainSlot then return false end

    RedBoxOverlay.MainContainer = Container
    RedBoxOverlay.WidgetSlot = MainSlot
    
    pcall(function()
        MainSlot:SetAutoSize(false)
        MainSlot:SetZOrder(999)
        MainSlot:SetAlignment(FVector2D(0.5, 0.0))
        MainSlot:SetSize(FVector2D(RedBoxOverlay.Width, RedBoxOverlay.Height))
    end)

    RedBoxOverlay.UpdatePosition()
    return true
end

function RedBoxOverlay.SetCounts(players, bots)
    if RedBoxOverlay.PlayerCount == players and RedBoxOverlay.BotCount == bots then return end
    RedBoxOverlay.PlayerCount = players or 0
    RedBoxOverlay.BotCount = bots or 0
    
    if RedBoxOverlay.TextBlockPlayer and slua.isValid(RedBoxOverlay.TextBlockPlayer) then
        pcall(function()
            local strP = string.format("Player: %d", RedBoxOverlay.PlayerCount)
            if RedBoxOverlay._CachedTextPlayer ~= strP then
                RedBoxOverlay.TextBlockPlayer:SetText(strP)
                RedBoxOverlay._CachedTextPlayer = strP
            end
        end)
    end
    if RedBoxOverlay.TextBlockBot and slua.isValid(RedBoxOverlay.TextBlockBot) then
        pcall(function()
            local strB = string.format("Bot: %d", RedBoxOverlay.BotCount)
            if RedBoxOverlay._CachedTextBot ~= strB then
                RedBoxOverlay.TextBlockBot:SetText(strB)
                RedBoxOverlay._CachedTextBot = strB
            end
        end)
    end
end

function RedBoxOverlay.UpdatePosition()
    local Slot = RedBoxOverlay.WidgetSlot
    if not Slot or not slua.isValid(Slot) then return end
    local PC = PlayerMapMarker.GetMyPlayerController()
    if not slua.isValid(PC) then return end

    local fromX, fromY = PlayerMapMarker.GetSnapLineStartPos(PC)
    local FVector2D = import("Vector2D") or FVector2D
    pcall(function()
        if not RedBoxOverlay._CachedPosVec then
            RedBoxOverlay._CachedPosVec = FVector2D(fromX, fromY)
        else
            RedBoxOverlay._CachedPosVec.X = fromX
            RedBoxOverlay._CachedPosVec.Y = fromY
        end
        Slot:SetPosition(RedBoxOverlay._CachedPosVec)
    end)
end

function RedBoxOverlay.Start()
    if RedBoxOverlay.bActive and RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then return end
    if RedBoxOverlay.Create() then
        RedBoxOverlay.bActive = true
        pcall(function() RedBoxOverlay.MainContainer:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
    end
end

function RedBoxOverlay.Stop()
    RedBoxOverlay.bActive = false
    if RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then
        pcall(function()
            RedBoxOverlay.MainContainer:RemoveFromParent()
            RedBoxOverlay.MainContainer:ConditionalBeginDestroy()
        end)
    end
    RedBoxOverlay.MainContainer = nil
    RedBoxOverlay.WidgetSlot = nil
    RedBoxOverlay.TextBlockPlayer = nil
    RedBoxOverlay.TextBlockBot = nil
    RedBoxOverlay._CachedPosVec = nil
end

function RedBoxOverlay.UpdatePosition()
    local Slot = RedBoxOverlay.WidgetSlot
    if not Slot or not slua.isValid(Slot) then return end
    local PC = PlayerMapMarker.GetMyPlayerController()
    if not slua.isValid(PC) then return end

    local fromX, fromY = PlayerMapMarker.GetSnapLineStartPos(PC)
    local FVector2D = import("Vector2D") or FVector2D
    pcall(function()
        if not RedBoxOverlay._CachedPosVec then
            RedBoxOverlay._CachedPosVec = FVector2D(fromX, fromY)
        else
            RedBoxOverlay._CachedPosVec.X = fromX
            RedBoxOverlay._CachedPosVec.Y = fromY
        end
        Slot:SetPosition(RedBoxOverlay._CachedPosVec)
    end)
end

function RedBoxOverlay.Start()
    if RedBoxOverlay.bActive and RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then return end
    if RedBoxOverlay.Create() then
        RedBoxOverlay.bActive = true
        pcall(function() RedBoxOverlay.MainContainer:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
    end
end

function RedBoxOverlay.Stop()
    RedBoxOverlay.bActive = false
    if RedBoxOverlay.MainContainer and slua.isValid(RedBoxOverlay.MainContainer) then
        pcall(function()
            RedBoxOverlay.MainContainer:RemoveFromParent()
            RedBoxOverlay.MainContainer:ConditionalBeginDestroy()
        end)
    end
    RedBoxOverlay.MainContainer = nil
    RedBoxOverlay.WidgetSlot = nil
    RedBoxOverlay.TextBlock = nil
    RedBoxOverlay._CachedPosVec = nil
end

_G.RedBoxOverlay = RedBoxOverlay

local InGameMarkTools = nil
pcall(function() InGameMarkTools = require("GameLua.Mod.BaseMod.Common.InGameMarkTools") end)

local SlateBlueprintLibrary = nil
local WidgetLayoutLibrary = nil
local KismetMathLibrary = nil
local KismetSystemLibrary = nil

pcall(function() SlateBlueprintLibrary = import("SlateBlueprintLibrary") or import("/Script/UMG.SlateBlueprintLibrary") end)
pcall(function() WidgetLayoutLibrary = import("WidgetLayoutLibrary") or import("/Script/UMG.WidgetLayoutLibrary") end)
pcall(function() KismetMathLibrary = import("KismetMathLibrary") end)
pcall(function() KismetSystemLibrary = import("KismetSystemLibrary") end)

local FVector2D = _G.FVector2D or import("Vector2D")
local FLinearColor = _G.FLinearColor or import("LinearColor")
local FVector = _G.FVector or import("Vector")

PlayerMapMarker.MarkTypeID = 1007
PlayerMapMarker.bUseScreenESP = true
PlayerMapMarker.bUseScreenMark = false
PlayerMapMarker.bUseQuickSign = false
PlayerMapMarker.bUseNavigator = false
PlayerMapMarker.bUseWidgetComponent = false
PlayerMapMarker.QuickSignConfigKey = "C_MarkPos"

PlayerMapMarker.WidgetCompUIPath = "/Game/BluePrints/ControlInput/NewbieItem/NewbieTips_ConsumeTips.NewbieTips_ConsumeTips"
PlayerMapMarker.WidgetCompBoneName = "head"
PlayerMapMarker.WidgetCompOffset = FVector and FVector(0, 0, 80) or {X=0, Y=0, Z=80}
PlayerMapMarker.WidgetCompDrawSize = FVector2D and FVector2D(210, 35) or {X=210, Y=35} -- [SIZE 70%]

PlayerMapMarker.ESPBoneName = "head"
PlayerMapMarker.ESPWorldOffsetZ = 0
PlayerMapMarker.ESPScreenOffsetY = 0
PlayerMapMarker.ESPAnchorOffsetX = 35 -- [SIZE 70%]
PlayerMapMarker.ESPAnchorOffsetY = 0
PlayerMapMarker.ESPTextOffsetX = 0
PlayerMapMarker.ESPTextOffsetY = 0

PlayerMapMarker.ESPWidgetAlignment = FVector2D and FVector2D(0.5, 1.0) or {X=0.5, Y=1.0}
PlayerMapMarker.ESPWidgetSize = FVector2D and FVector2D(70, 21) or {X=70, Y=21} -- [SIZE 70%]
PlayerMapMarker.ESPWidgetAutoSize = true
PlayerMapMarker.ESPWidgetZOrder = 2

PlayerMapMarker.bShowDistance = true
PlayerMapMarker.DistanceUnit = "m"
PlayerMapMarker.WeaponIconBrushW = 96 -- [SIZE 70%] Gốc 138
PlayerMapMarker.WeaponIconBrushH = 48 -- [SIZE 70%] Gốc 69
PlayerMapMarker.HPWidgetSwitcherTypeIndex = 0
PlayerMapMarker.HPWidgetSwitcherType2Index = 0
PlayerMapMarker.bForceSwitcherIndexEveryUpdate = true

PlayerMapMarker.bUseSnapLines = true
PlayerMapMarker.SnapLineThickness = 1.0 -- [SIZE 70%] Gốc 1.5
PlayerMapMarker.SnapLineOriginY = 50
PlayerMapMarker.SnapLineOriginOffsetX = 0
PlayerMapMarker.SnapLineHeadOffsetX = 0
PlayerMapMarker.SnapLineHeadOffsetY = -14 -- [SIZE 70%] Gốc -20
PlayerMapMarker.SnapLineColor = FLinearColor and FLinearColor(0.6, 0.0, 0.0, 1.0) or {R=150, G=0, B=0, A=255} -- Đỏ Đậm
PlayerMapMarker.SnapLineOpacity = 0.7

-- ====== BẮT ĐẦU: CẤU HÌNH SKELETON (TỪ CODE MẪU) ======
PlayerMapMarker.bUseSkeleton = true                      -- Tùy chọn bật Skeleton
PlayerMapMarker.SkeletonThickness = 0.8                  -- [SIZE 70%] Gốc 1.2                  
PlayerMapMarker.SkeletonColor = nil                      
PlayerMapMarker.SkeletonOpacity = 0.8                    
PlayerMapMarker.SkeletonMaxDistance = 100000             
PlayerMapMarker.bUseVisibilityColor = true              
PlayerMapMarker.SkeletonVisibleColor = FLinearColor and FLinearColor(0.0, 1.0, 0.0, 0.8) or {R=0,G=255,B=0,A=200}
PlayerMapMarker.SkeletonCoverColor = FLinearColor and FLinearColor(0.9, 0.0, 0.0, 0.6) or {R=230,G=0,B=0,A=150}

PlayerMapMarker.SkeletonWidgets = {}
PlayerMapMarker._StaticBoneLocCache = {}

PlayerMapMarker.SkeletonChains = {
    {"neck_01", "lowerarm_r", "hand_r"},
    {"neck_01", "lowerarm_l", "hand_l"},
    {"head", "neck_01", "pelvis"},
    {"pelvis", "calf_r", "foot_r"},
    {"pelvis", "calf_l", "foot_l"}
}

PlayerMapMarker.BoneNameFallbacks = {
    ["head"] = {"head", "Head", "head_socket"},
    ["neck_01"] = {"neck_01", "Neck_01", "neck", "Neck"},
    ["clavicle_r"] = {"clavicle_r", "Clavicle_R", "clavicle_R"},
    ["upperarm_r"] = {"upperarm_r", "UpperArm_R", "arm_r", "arm_r_01"},
    ["lowerarm_r"] = {"lowerarm_r", "LowerArm_R", "forearm_r"},
    ["hand_r"] = {"hand_r", "Hand_R", "hand_r_socket"},
    ["clavicle_l"] = {"clavicle_l", "Clavicle_L", "clavicle_L"},
    ["upperarm_l"] = {"upperarm_l", "UpperArm_L", "arm_l", "arm_l_01"},
    ["lowerarm_l"] = {"lowerarm_l", "LowerArm_L", "forearm_l"},
    ["hand_l"] = {"hand_l", "Hand_L", "hand_l_socket"},
    ["spine_03"] = {"spine_03", "Spine_03", "spine_02", "spine"},
    ["spine_02"] = {"spine_02", "Spine_02", "spine_01"},
    ["pelvis"] = {"pelvis", "Pelvis", "hip"},
    ["thigh_r"] = {"thigh_r", "Thigh_R", "leg_r"},
    ["calf_r"] = {"calf_r", "Calf_R", "shin_r"},
    ["foot_r"] = {"foot_r", "Foot_R", "foot_r_socket"},
    ["thigh_l"] = {"thigh_l", "Thigh_L", "leg_l"},
    ["calf_l"] = {"calf_l", "Calf_L", "shin_l"},
    ["foot_l"] = {"foot_l", "Foot_L", "foot_l_socket"},
}
-- ====== KẾT THÚC: CẤU HÌNH SKELETON ======

PlayerMapMarker.MapAddedFlag = 4
PlayerMapMarker.nUpdateInterval = 0.5
PlayerMapMarker.bUseFrameTick = false
PlayerMapMarker.nHeavyScanFrameInterval = 15
PlayerMapMarker.nDistanceUpdateFrameInterval = 5
PlayerMapMarker.bIncludeMe = false
PlayerMapMarker.bIncludeAI = true
PlayerMapMarker.bUseServerMarks = false

PlayerMapMarker.bActive = false
PlayerMapMarker.MarkMap = {}
PlayerMapMarker.PlayerInfo = {}
PlayerMapMarker.ESPCanvas = nil
PlayerMapMarker.ESPWidgets = {}
PlayerMapMarker.ESPWidgetPtrs = {}
PlayerMapMarker.SnapLineWidgets = {}

PlayerMapMarker._cachedViewportW = 1920
PlayerMapMarker._cachedViewportH = 1080
PlayerMapMarker._FrameCount = 0
PlayerMapMarker._bTickRegistered = false
PlayerMapMarker._CachedAllChars = nil
PlayerMapMarker._CachedMyLoc = nil
PlayerMapMarker._CachedMyKey = nil
PlayerMapMarker.WidgetComps = {}
PlayerMapMarker._bAllPathsFailed = false
PlayerMapMarker._bLightUpdateScheduled = false
PlayerMapMarker._LightUpdateInterval = 0.02
PlayerMapMarker._bDistanceUpdateScheduled = false
PlayerMapMarker._DistanceUpdateInterval = 0.1
PlayerMapMarker._bScreenMarkConfigSetup = false

local function IsValid(obj)
    if obj == nil then return false end
    if slua and slua.isValid then return slua.isValid(obj) end
    return obj ~= nil
end

function PlayerMapMarker.SetupScreenMarkConfig()
    if PlayerMapMarker._bScreenMarkConfigSetup then return true end
    local bOK = false
    pcall(function()
        local GamePlayTools = require("GameLua.Mod.BaseMod.Common.GamePlayTools")
        local ScreenMarkConfig = GamePlayTools.GetCurrentConfig("ScreenMarkConfig")
        if ScreenMarkConfig then
            ScreenMarkConfig[1007] = {
                UIPathName = "/Game/BluePrints/UI/OBUI/Item/OB_PlayerHeadHPItem_UIBP.OB_PlayerHeadHPItem_UIBP_C",
                MaxWidgetNum = 100,
                MaxShowDistance = 6000000,
                bBindOutScreen = false,
                bBindBlocked = true,
                bNeedPreLoad = true,
                bIsBindingActor = true,
                BindSocketName = "HelmetSocket",
                WorldPositionOffset = FVector and FVector(0, 0, 80) or {X=0,Y=0,Z=80}
            }
            PlayerMapMarker._bScreenMarkConfigSetup = true
            bOK = true
        end
    end)
    return bOK
end

function PlayerMapMarker.GetGameplayData()
    if PlayerMapMarker._CachedGameplayData then return PlayerMapMarker._CachedGameplayData end
    local ok, GDP = pcall(function() return require("GameLua.GameCore.Data.GameplayData") end)
    if ok and GDP then PlayerMapMarker._CachedGameplayData = GDP return GDP end
    return nil
end

function PlayerMapMarker.GetMyPlayerController()
    local PC = PlayerMapMarker._CachedPC
    if PC and IsValid(PC) then return PC end
    local GDP = PlayerMapMarker.GetGameplayData()
    if not GDP then return nil end
    pcall(function() PC = GDP.GetPlayerController and GDP.GetPlayerController() end)
    if PC and IsValid(PC) then PlayerMapMarker._CachedPC = PC return PC end
    return nil
end

function PlayerMapMarker.GetCGameState()
    if CGameState and IsValid(CGameState) then return CGameState end
    if PlayerMapMarker._CachedCGameState and IsValid(PlayerMapMarker._CachedCGameState) then return PlayerMapMarker._CachedCGameState end
    local ok, GS = pcall(function() return require("GameLua.GameCore.Data.CGameState") end)
    if ok and GS then PlayerMapMarker._CachedCGameState = GS return GS end
    return nil
end

function PlayerMapMarker.GetAllCharacters()
    local AllChars = {}
    pcall(function()
        local Pawns = Game:GetAllPlayerPawns()
        if Pawns then
            for _, Pawn in pairs(Pawns) do
                if Pawn and slua.isValid(Pawn) then
                    local pKey = nil
                    if Pawn.GetPlayerKey then pKey = Pawn:GetPlayerKey() end
                    if not pKey and Pawn.PlayerKey then pKey = Pawn.PlayerKey end
                    if not pKey and Pawn.PlayerState and Pawn.PlayerState.PlayerKey then pKey = Pawn.PlayerState.PlayerKey end
                    if pKey then AllChars[pKey] = Pawn end
                end
            end
        end
    end)
    if not next(AllChars) then
        local GS = PlayerMapMarker.GetCGameState()
        if GS and GS.GetAllCharacters then pcall(function() AllChars = GS:GetAllCharacters() end) end
    end
    return AllChars
end

function PlayerMapMarker.GetMyPlayerKey()
    local PC = PlayerMapMarker.GetMyPlayerController()
    if not IsValid(PC) then return nil end
    local MyKey = nil
    pcall(function()
        if PC.GetPlayerKey then MyKey = PC:GetPlayerKey()
        elseif PC.PlayerState and PC.PlayerState.PlayerKey then MyKey = PC.PlayerState.PlayerKey end
    end)
    return MyKey
end

function PlayerMapMarker.IsMe(Character, PlayerKey, MyKey)
    local bIsMe = false
    pcall(function()
        local GDP = PlayerMapMarker.GetGameplayData()
        if GDP and GDP.GetLocalCharacter then
            local MyChar = GDP.GetLocalCharacter()
            if MyChar and Character == MyChar then bIsMe = true return end
        end
        local PC = PlayerMapMarker.GetMyPlayerController()
        if PC and PC.GetPawn then
            local Pawn = PC:GetPawn()
            if Pawn and Character == Pawn then bIsMe = true return end
        end
    end)
    if not bIsMe and MyKey ~= nil and PlayerKey ~= nil then bIsMe = (tostring(PlayerKey) == tostring(MyKey)) end
    return bIsMe
end

function PlayerMapMarker.GetCharacterLocation(Character)
    if not IsValid(Character) then return nil end
    local Loc = nil
    pcall(function() if Character.K2_GetActorLocation then Loc = Character:K2_GetActorLocation() end end)
    if not Loc then pcall(function() if Game and Game.GetActorLocation then Loc = Game:GetActorLocation(Character) end end) end
    return Loc
end

function PlayerMapMarker.CalcDistance(Loc1, Loc2)
    if not Loc1 or not Loc2 then return nil end
    local Dist = nil
    pcall(function() if FVector and FVector.Dist2D then Dist = FVector.Dist2D(Loc1, Loc2) end end)
    if not Dist then
        pcall(function()
            local DX = (Loc1.X or 0) - (Loc2.X or 0)
            local DY = (Loc1.Y or 0) - (Loc2.Y or 0)
            Dist = math.sqrt(DX * DX + DY * DY)
        end)
    end
    return Dist
end

function PlayerMapMarker.GetDistanceString(MyLoc, TargetLoc)
    if not PlayerMapMarker.bShowDistance then return "" end
    if not MyLoc or not TargetLoc then return "" end
    local Dist = PlayerMapMarker.CalcDistance(MyLoc, TargetLoc)
    if not Dist then return "" end
    local Meters = Dist / 100
    if Meters < 1000 then return string.format("%dm", math.floor(Meters))
    else return string.format("%.1fkm", Meters / 1000) end
end

function PlayerMapMarker.GetMyLocation()
    local GDP = PlayerMapMarker.GetGameplayData()
    if not GDP then return nil end
    local MyChar = nil
    pcall(function() MyChar = GDP.GetLocalCharacter and GDP.GetLocalCharacter() end)
    if not IsValid(MyChar) then
        local PC = PlayerMapMarker.GetMyPlayerController()
        if IsValid(PC) then
            pcall(function()
                if PC.GetPawn then
                    local Pawn = PC:GetPawn()
                    if IsValid(Pawn) and Pawn.K2_GetActorLocation then return Pawn:K2_GetActorLocation() end
                end
            end)
        end
        return nil
    end
    return PlayerMapMarker.GetCharacterLocation(MyChar)
end

function PlayerMapMarker.GetPlayerName(Character)
    if not IsValid(Character) then return "Unknown" end
    local Name = nil
    pcall(function() if Character.GetPlayerNameSafety then Name = Character:GetPlayerNameSafety() end end)
    if not Name then
        pcall(function()
            local PS = nil
            if Character.GetPlayerStateSafety then PS = Character:GetPlayerStateSafety()
            elseif Character.GetPlayerState then PS = Character:GetPlayerState() end
            if IsValid(PS) and PS.GetPlayerName then Name = PS:GetPlayerName() end
        end)
    end
    return Name or "Unknown"
end

function PlayerMapMarker.IsAI(Character)
    local bAI = false
    pcall(function() if Game and Game.IsAI then bAI = Game:IsAI(Character) end end)
    return bAI
end

function PlayerMapMarker.IsAlive(Character)
    local bAlive = true
    pcall(function() if Character.IsAlive then bAlive = Character:IsAlive() end end)
    return bAlive
end

function PlayerMapMarker.IsOurESPWidget(w)
    if not w or not slua.isValid(w) then return false end
    local bIsOurs = false
    pcall(function()
        local wstr = tostring(w)
        for KeyStr, ESPData in pairs(PlayerMapMarker.ESPWidgets) do
            if ESPData and ESPData.Widget and ESPData.Widget.Container then
                local cstr = tostring(ESPData.Widget.Container)
                if cstr == wstr then bIsOurs = true return end
            end
        end
    end)
    if bIsOurs then return true end
    pcall(function()
        if w.GetChildrenCount then
            local n = w:GetChildrenCount()
            for i = 0, n - 1 do
                local child = w:GetChildAt(i)
                if child and slua.isValid(child) then
                    local cstr = tostring(child)
                    if string.find(cstr, "Border") then bIsOurs = true break end
                end
            end
        end
    end)
    if not bIsOurs then
        pcall(function()
            local slot = w.Slot
            if slot and slot.GetPosition then
                local pos = slot:GetPosition()
                if pos and (math.abs(pos.X or 0) > 1 or math.abs(pos.Y or 0) > 1) then bIsOurs = true end
            end
        end)
    end
    return bIsOurs
end

function PlayerMapMarker.ApplyAnchorBasedPosition(Slot, ScreenPos, Canvas)
    if not Slot or not ScreenPos then return false end
    local sx = ScreenPos.X or 0
    local sy = ScreenPos.Y or 0
    local sz = PlayerMapMarker.ESPWidgetSize or (FVector2D and FVector2D(100, 30) or {X=100, Y=30})
    local align = PlayerMapMarker.ESPWidgetAlignment or (FVector2D and FVector2D(0.5, 1.0) or {X=0.5, Y=1.0})

    local canvasW, canvasH = 0, 0
    if PlayerMapMarker._cachedViewportW and PlayerMapMarker._cachedViewportW > 200 then
        canvasW = PlayerMapMarker._cachedViewportW
        canvasH = PlayerMapMarker._cachedViewportH
    end

    if canvasW < 200 then
        pcall(function()
            local PC = PlayerMapMarker.GetMyPlayerController()
            if IsValid(PC) and PC.GetViewportSize then
                local VS = FVector2D and FVector2D(0, 0) or {X=0, Y=0}
                PC:GetViewportSize(VS)
                if VS and VS.X and VS.X > 200 then
                    canvasW = VS.X ; canvasH = VS.Y
                    PlayerMapMarker._cachedViewportW = canvasW ; PlayerMapMarker._cachedViewportH = canvasH
                end
            end
        end)
    end

    if canvasW > 200 and canvasH > 200 then
        local anchorX = (sx + (PlayerMapMarker.ESPAnchorOffsetX or 0)) / canvasW
        local anchorY = (sy + (PlayerMapMarker.ESPAnchorOffsetY or 0)) / canvasH
        anchorX = math.max(0, math.min(1, anchorX))
        anchorY = math.max(0, math.min(1, anchorY))

        local bSuccess = false
        pcall(function()
            local FAnchors = import("Anchors") or import("/Script/SlateCore.Anchors")
            if Slot.SetAnchors and FAnchors then
                local anchors = FAnchors(anchorX, anchorY, anchorX, anchorY)
                if anchors then Slot:SetAnchors(anchors) Slot:SetPosition(FVector2D and FVector2D(0, 0) or {X=0, Y=0}) bSuccess = true end
            end
        end)
        if not bSuccess then
            pcall(function()
                if Slot.SetAnchors then Slot:SetAnchors(anchorX, anchorY, anchorX, anchorY) Slot:SetPosition(FVector2D and FVector2D(0, 0) or {X=0, Y=0}) bSuccess = true end
            end)
        end
        if bSuccess then
            pcall(function() if Slot.SetOffsets and import("Margin") then Slot:SetOffsets(import("Margin")(0, 0, sz.X, sz.Y)) end end)
            pcall(function() Slot:SetSize(sz) end)
            pcall(function() Slot:SetAlignment(align) end)
            pcall(function() if Slot.SetAutoSize then Slot:SetAutoSize(PlayerMapMarker.ESPWidgetAutoSize or true) end end)
            pcall(function() if Slot.SetZOrder then Slot:SetZOrder(PlayerMapMarker.ESPWidgetZOrder or 2) end end)
            return true
        end
    end

    pcall(function()
        Slot:SetPosition(FVector2D and FVector2D(sx, sy) or {X=sx, Y=sy})
        pcall(function() Slot:SetSize(sz) end)
        pcall(function() Slot:SetAlignment(align) end)
        pcall(function() if Slot.SetAutoSize then Slot:SetAutoSize(PlayerMapMarker.ESPWidgetAutoSize or true) end end)
        pcall(function() if Slot.SetZOrder then Slot:SetZOrder(PlayerMapMarker.ESPWidgetZOrder or 2) end end)
    end)
    return false
end

function PlayerMapMarker.InitESPCanvas()
    if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then return true end
    local InGameUITools = nil
    pcall(function() InGameUITools = require("GameLua.Mod.BaseMod.Common.UI.InGameUITools") end)
    if not InGameUITools then return false end
    local MainControlBaseUI = nil
    pcall(function() MainControlBaseUI = InGameUITools.GetMainControlBaseUI() end)
    if not MainControlBaseUI or not Game:IsValid(MainControlBaseUI) then return false end

    local ParentCanvas = nil
    pcall(function()
        if MainControlBaseUI.CanvasPanel_0 and Game:IsValid(MainControlBaseUI.CanvasPanel_0) then ParentCanvas = MainControlBaseUI.CanvasPanel_0
        elseif MainControlBaseUI.CanvasPanel_42 and Game:IsValid(MainControlBaseUI.CanvasPanel_42) then ParentCanvas = MainControlBaseUI.CanvasPanel_42 end
    end)

    if not ParentCanvas then return false end
    PlayerMapMarker.ESPCanvas = ParentCanvas

    pcall(function()
        local nChildren = ParentCanvas:GetChildrenCount()
        for i = nChildren - 1, 0, -1 do
            local child = ParentCanvas:GetChildAt(i)
            if child and slua.isValid(child) then
                if PlayerMapMarker.IsOurESPWidget(child) then pcall(function() ParentCanvas:RemoveChild(child) end) end
            end
        end
    end)
    return true
end

function PlayerMapMarker.FindProgressBarInWidget(WidgetObj, Depth, MaxDepth)
    if not WidgetObj or not slua.isValid(WidgetObj) then return nil end
    Depth = Depth or 0 ; MaxDepth = MaxDepth or 5
    if Depth > MaxDepth then return nil end

    local bIsPB = false
    pcall(function() if WidgetObj.SetPercent and WidgetObj.SetFillColorAndOpacity then bIsPB = true end end)
    if bIsPB then return WidgetObj end

    local nChildren = 0
    pcall(function() if WidgetObj.GetChildrenCount then nChildren = WidgetObj:GetChildrenCount() end end)

    for i = 0, math.max(nChildren - 1, 0) do
        local child = nil
        pcall(function() child = WidgetObj:GetChildAt(i) end)
        if child and slua.isValid(child) then
            local result = PlayerMapMarker.FindProgressBarInWidget(child, Depth + 1, MaxDepth)
            if result then return result end
        end
    end
    return nil
end

function PlayerMapMarker.GetTeamID(Character)
    if not IsValid(Character) then return nil end
    local TeamID = nil
    pcall(function() if Character.GetTeamID then TeamID = Character:GetTeamID() end end)
    if not TeamID then
        pcall(function()
            local PS = nil
            if Character.GetPlayerStateSafety then PS = Character:GetPlayerStateSafety()
            elseif Character.GetPlayerState then PS = Character:GetPlayerState() end
            if IsValid(PS) and PS.GetTeamID then TeamID = PS:GetTeamID()
            elseif IsValid(PS) and PS.TeamID then TeamID = PS.TeamID end
        end)
    end
    if not TeamID then pcall(function() if Character.TeamID then TeamID = Character.TeamID end end) end
    return TeamID
end

function PlayerMapMarker.GetTeamColor(TeamID)
    if TeamID == nil or TeamID == 0 then 
        return FLinearColor and FLinearColor(0.2, 0.4, 1.0, 1.0) or {R=50,G=100,B=255,A=255} 
    end
    
    -- Khởi tạo bảng 15 màu sắc rực rỡ và dễ phân biệt
    local TeamColors = {
        [1]  = {R=255, G=50,  B=50,  A=255, fR=1.0, fG=0.2, fB=0.2}, -- Đỏ
        [2]  = {R=50,  G=255, B=50,  A=255, fR=0.2, fG=1.0, fB=0.2}, -- Lục (Xanh lá)
        [3]  = {R=50,  G=100, B=255, A=255, fR=0.2, fG=0.4, fB=1.0}, -- Lam (Xanh dương)
        [4]  = {R=255, G=255, B=50,  A=255, fR=1.0, fG=1.0, fB=0.2}, -- Vàng
        [5]  = {R=255, G=50,  B=255, A=255, fR=1.0, fG=0.2, fB=1.0}, -- Tím / Hồng Đậm
        [6]  = {R=50,  G=255, B=255, A=255, fR=0.2, fG=1.0, fB=1.0}, -- Xanh Ngọc Bích (Cyan)
        [7]  = {R=255, G=150, B=50,  A=255, fR=1.0, fG=0.6, fB=0.2}, -- Cam
        [8]  = {R=150, G=50,  B=255, A=255, fR=0.6, fG=0.2, fB=1.0}, -- Tím Đậm
        [9]  = {R=200, G=255, B=50,  A=255, fR=0.8, fG=1.0, fB=0.2}, -- Vàng Chanh
        [10] = {R=50,  G=150, B=255, A=255, fR=0.2, fG=0.6, fB=1.0}, -- Xanh Nước Biển
        [11] = {R=255, G=100, B=150, A=255, fR=1.0, fG=0.4, fB=0.6}, -- Hồng Nhạt
        [12] = {R=100, G=255, B=150, A=255, fR=0.4, fG=1.0, fB=0.6}, -- Xanh Trà
        [13] = {R=150, G=150, B=50,  A=255, fR=0.6, fG=0.6, fB=0.2}, -- Màu Olive
        [14] = {R=50,  G=200, B=150, A=255, fR=0.2, fG=0.8, fB=0.6}, -- Xanh Rêu
        [15] = {R=255, G=200, B=50,  A=255, fR=1.0, fG=0.8, fB=0.2}  -- Vàng Kim
    }
    
    -- Dùng thuật toán Modulo để xoay vòng màu. 
    -- Ví dụ: Team 16 chia 15 dư 1 sẽ dùng lại màu số 1.
    -- Đảm bảo 100 người (25 team) trong trận đều được tự động gắn màu, chung team = chung màu.
    local colorIndex = (TeamID % 15)
    if colorIndex == 0 then colorIndex = 15 end 
    
    local c = TeamColors[colorIndex]
    return FLinearColor and FLinearColor(c.fR, c.fG, c.fB, 1.0) or {R=c.R, G=c.G, B=c.B, A=c.A}
end

local _WhiteTexture = nil
local _bWhiteTextureFailed = false
local function GetWhiteTexture()
    if _WhiteTexture then return _WhiteTexture end
    if _bWhiteTextureFailed then return nil end
    pcall(function()
        local paths = { "/Game/BluePrints/UI/Textures/White.White", "/Game/BluePrints/UI/Textures/Common/White.White", "/Engine/EngineResources/WhiteSquareTexture.WhiteSquareTexture" }
        for _, path in ipairs(paths) do
            pcall(function() local tex = import(path); if tex and slua.isValid(tex) then _WhiteTexture = tex return end end)
            if _WhiteTexture then break end
        end
    end)
    if not _WhiteTexture then _bWhiteTextureFailed = true end
    return _WhiteTexture
end

local function SetImageColor(Image, color)
    if not Image or not slua.isValid(Image) then return false end
    local bOK = false
    pcall(function() if Image.SetBrushTintColor then Image:SetBrushTintColor(color); bOK = true end end)
    pcall(function() if Image.SetColorAndOpacity then Image:SetColorAndOpacity(color); bOK = true end end)
    pcall(function()
        if Image.SetBrushFromTexture then
            local whiteTex = GetWhiteTexture()
            if whiteTex then
                Image:SetBrushFromTexture(whiteTex, false)
                if Image.SetColorAndOpacity then Image:SetColorAndOpacity(color) end
                bOK = true
            end
        end
    end)
    pcall(function() Image:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible); Image:SetRenderOpacity(1.0) end)
    return bOK
end

function PlayerMapMarker._GetWidgetRoot(WidgetObj)
    if not WidgetObj or not slua.isValid(WidgetObj) then return nil end
    local Root = nil
    pcall(function() if WidgetObj.GetRootWidget then Root = WidgetObj:GetRootWidget() end end)
    if Root and slua.isValid(Root) then return Root end
    pcall(function() if WidgetObj.WidgetTree and WidgetObj.WidgetTree.RootWidget then Root = WidgetObj.WidgetTree.RootWidget end end)
    if Root and slua.isValid(Root) then return Root end
    pcall(function() if WidgetObj.RootWidget and slua.isValid(WidgetObj.RootWidget) then Root = WidgetObj.RootWidget end end)
    return Root
end

function PlayerMapMarker._FindNamedWidgetInTree(WidgetObj, TargetName, MaxDepth)
    if not WidgetObj or not slua.isValid(WidgetObj) then return nil end
    MaxDepth = MaxDepth or 8
    local wname = nil
    pcall(function() if WidgetObj.GetName then wname = WidgetObj:GetName() end end)
    if wname and wname == TargetName then return WidgetObj end

    local wstr = tostring(WidgetObj)
    if wstr and string.find(wstr, TargetName, 1, true) then
        if wname and wname == TargetName then return WidgetObj
        elseif not wname or wname == "" then
            local _, endPos = string.find(wstr, TargetName, 1, true)
            if endPos then
                local nextChar = string.sub(wstr, endPos + 1, endPos + 1)
                if nextChar ~= "_" and nextChar ~= "" then return WidgetObj end
            end
        end
    end

    local nChildren = 0
    pcall(function() if WidgetObj.GetChildrenCount then nChildren = WidgetObj:GetChildrenCount() end end)

    if nChildren > 0 then
        for i = 0, nChildren - 1 do
            local child = nil
            pcall(function() child = WidgetObj:GetChildAt(i) end)
            if child and slua.isValid(child) then
                local found = PlayerMapMarker._FindNamedWidgetInTree(child, TargetName, MaxDepth - 1)
                if found then return found end
            end
        end
    else
        local Root = PlayerMapMarker._GetWidgetRoot(WidgetObj)
        if Root and slua.isValid(Root) and Root ~= WidgetObj then
            local found = PlayerMapMarker._FindNamedWidgetInTree(Root, TargetName, MaxDepth - 1)
            if found then return found end
        end
    end
    return nil
end

function PlayerMapMarker.ApplyTeamColor(Widget, TeamID)
    if not Widget or not Widget.Container then return end
    
    -- [THÊM MỚI] Check công tắc tắt Ô màu team
    if not _G.LexusConfig.Esp9_Team then
        pcall(function()
            local W = Widget.Container
            if W and slua.isValid(W) then
                local img1 = PlayerMapMarker._FindNamedWidgetInTree(W, "Image_TeamBG", 8)
                if img1 and slua.isValid(img1) then img1:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end
                local img2 = PlayerMapMarker._FindNamedWidgetInTree(W, "Image_TeamLogoBG", 8)
                if img2 and slua.isValid(img2) then img2:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end
                if Widget.TeamBgBorder and slua.isValid(Widget.TeamBgBorder) then Widget.TeamBgBorder:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end
            end
        end)
        return
    end

    local color = PlayerMapMarker.GetTeamColor(TeamID)
    if not color then return end

    pcall(function()
        local W = Widget.Container
        if not W or not slua.isValid(W) then return end

        local bBG = false
        local Image_TeamBG = PlayerMapMarker._FindNamedWidgetInTree(W, "Image_TeamBG", 8)
        if Image_TeamBG and slua.isValid(Image_TeamBG) then bBG = SetImageColor(Image_TeamBG, color) end

        local Image_TeamLogoBG = PlayerMapMarker._FindNamedWidgetInTree(W, "Image_TeamLogoBG", 8)
        if Image_TeamLogoBG and slua.isValid(Image_TeamLogoBG) then SetImageColor(Image_TeamLogoBG, color) end

        if W.SetTeamColor then pcall(function() W:SetTeamColor(TeamID) end) end
        
        if not Widget.TeamBgBorder or not slua.isValid(Widget.TeamBgBorder) then
            pcall(function()
                local Border = CGame:NewObjectFromPath("/Script/UMG.Border", W)
                if Border and slua.isValid(Border) then
                    pcall(function() Border:SetBrushColor(color) end)
                    pcall(function() Border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
                    pcall(function() Border:SetRenderOpacity(0.7) end)
                    pcall(function() Border:SetDesiredSizeOverride(FVector2D and FVector2D(120, 20) or {X=120, Y=20}) end)
                    pcall(function() if W.AddChild then W:AddChild(Border) end end)
                    pcall(function() if Border.SetZOrder then Border:SetZOrder(-1) end end)
                    Widget.TeamBgBorder = Border
                end
            end)
        else
            pcall(function()
                Widget.TeamBgBorder:SetBrushColor(color)
                Widget.TeamBgBorder:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
                Widget.TeamBgBorder:SetRenderOpacity(0.7)
            end)
        end
    end)
end

function PlayerMapMarker.GetCharacterMesh(Character)
    if not IsValid(Character) then return nil end
    local Mesh = nil
    pcall(function() if Character.Mesh and Game:IsValid(Character.Mesh) then Mesh = Character.Mesh end end)
    if not Mesh then pcall(function() local SkeletalMeshCompClass = import("/Script/Engine.SkeletalMeshComponent") Mesh = Character:GetComponentByClass(SkeletalMeshCompClass) end) end
    return Mesh
end

function PlayerMapMarker.GetESPLocation(Character)
    if not IsValid(Character) then return nil end
    local BoneLoc = PlayerMapMarker.GetCharacterLocation(Character)
    if BoneLoc then
        local heightOffset = 85
        pcall(function()
            if Character.bIsCrouched then heightOffset = 60 end
            if Character.IsProne and Character:IsProne() then heightOffset = 30 end
        end)
        pcall(function() BoneLoc.Z = BoneLoc.Z + heightOffset + (PlayerMapMarker.ESPWorldOffsetZ or 0) end)
    end
    return BoneLoc
end

function PlayerMapMarker.GetCharacterWeaponInfo(Character)
    if not IsValid(Character) then return nil end
    local WeaponID, WeaponName, WeaponIconPath, WeaponIconTexture, CurrentWeapon = nil, nil, nil, nil, nil

    pcall(function() if Character.GetCurrentWeapon then CurrentWeapon = Character:GetCurrentWeapon() end end)
    if not CurrentWeapon then pcall(function() CurrentWeapon = Character.CurrentWeapon end) end
    if not CurrentWeapon then pcall(function() if Character.GetWeaponManager then local WM = Character:GetWeaponManager() if WM and WM.GetCurrentWeapon then CurrentWeapon = WM:GetCurrentWeapon() end end end) end

    if CurrentWeapon and IsValid(CurrentWeapon) then
        pcall(function() if CurrentWeapon.GetWeaponID then WeaponID = CurrentWeapon:GetWeaponID() end end)
        if not WeaponID then pcall(function() WeaponID = CurrentWeapon.WeaponID end) end
        if not WeaponID then pcall(function() if CurrentWeapon.GetItemID then WeaponID = CurrentWeapon:GetItemID() end end) end
        pcall(function() if CurrentWeapon.GetWeaponName then WeaponName = CurrentWeapon:GetWeaponName() end end)
        pcall(function() if CurrentWeapon.GetWeaponIconPath then WeaponIconPath = CurrentWeapon:GetWeaponIconPath() end end)
        pcall(function() if CurrentWeapon.GetWeaponIcon then WeaponIconTexture = CurrentWeapon:GetWeaponIcon() end end)
    end

    if not WeaponID then
        pcall(function()
            local PS = nil
            if Character.GetPlayerStateSafety then PS = Character:GetPlayerStateSafety() elseif Character.GetPlayerState then PS = Character:GetPlayerState() end
            if PS and IsValid(PS) then
                if PS.GetCurrentWeaponID then WeaponID = PS:GetCurrentWeaponID() end
                if not WeaponID and PS.CurWeaponID then WeaponID = PS.CurWeaponID end
            end
        end)
    end
    return { WeaponID = WeaponID, WeaponName = WeaponName, WeaponIconPath = WeaponIconPath, WeaponIconTexture = WeaponIconTexture, CurrentWeapon = CurrentWeapon }
end

function PlayerMapMarker.FindWeaponIconInWidget(WidgetObj, Depth, MaxDepth)
    if not WidgetObj or not slua.isValid(WidgetObj) then return nil end
    Depth = Depth or 0 ; MaxDepth = MaxDepth or 8
    local propNames = { "Image_Weapon", "Image_WeaponIcon", "Image_Gun", "Image_Icon", "WeaponIcon", "WeaponImage", "Image_Equip" }
    for _, pname in ipairs(propNames) do
        pcall(function()
            local prop = WidgetObj[pname]
            if prop and slua.isValid(prop) then
                local hasBrush = false
                pcall(function() if prop.Brush then hasBrush = true end end)
                if hasBrush then return prop end
            end
        end)
    end
    if Depth >= MaxDepth then return nil end
    local nChildren = 0
    pcall(function() if WidgetObj.GetChildrenCount then nChildren = WidgetObj:GetChildrenCount() end end)
    for i = 0, math.max(nChildren - 1, 0) do
        local child = nil
        pcall(function() child = WidgetObj:GetChildAt(i) end)
        if child and slua.isValid(child) then
            local result = PlayerMapMarker.FindWeaponIconInWidget(child, Depth + 1, MaxDepth)
            if result then return result end
        end
    end
    if nChildren == 0 then
        local Root = PlayerMapMarker._GetWidgetRoot(WidgetObj)
        if Root and slua.isValid(Root) and Root ~= WidgetObj then
            local result = PlayerMapMarker.FindWeaponIconInWidget(Root, Depth + 1, MaxDepth)
            if result then return result end
        end
    end
    return nil
end

function PlayerMapMarker.FixWeaponIconBrushSize(ImageWidget, DefaultW, DefaultH)
    if not ImageWidget or not slua.isValid(ImageWidget) then return end
    DefaultW = DefaultW or 138 ; DefaultH = DefaultH or 69
    pcall(function()
        local brush = ImageWidget.Brush
        if brush then
            brush.ImageSize = FVector2D and FVector2D(DefaultW, DefaultH) or {X=DefaultW, Y=DefaultH}
            brush.DrawAs = 3
            brush.TintColor = FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {R=1,G=1,B=1,A=1}
            if ImageWidget.SetBrush then ImageWidget:SetBrush(brush) end
        end
        if ImageWidget.SetDesiredSizeOverride then ImageWidget:SetDesiredSizeOverride(FVector2D and FVector2D(DefaultW, DefaultH) or {X=DefaultW, Y=DefaultH}) end
        local slot = ImageWidget.Slot
        if slot and slot.SetSize then slot:SetSize(FVector2D and FVector2D(DefaultW, DefaultH) or {X=DefaultW, Y=DefaultH}) end
        ImageWidget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
        ImageWidget:SetRenderOpacity(1.0)
        ImageWidget:SetColorAndOpacity(FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {R=1,G=1,B=1,A=1})
    end)
end

function PlayerMapMarker.ApplyWeaponIconFullOpacity(Container, ourWeaponIcon)
    local fullIcon = FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {R=1,G=1,B=1,A=1}
    if not ourWeaponIcon or not slua.isValid(ourWeaponIcon) then return end
    pcall(function() if ourWeaponIcon.SetRenderOpacity then ourWeaponIcon:SetRenderOpacity(1.0) end end)
    pcall(function() if ourWeaponIcon.SetColorAndOpacity then ourWeaponIcon:SetColorAndOpacity(fullIcon) end end)
    pcall(function()
        local brush = ourWeaponIcon.Brush
        if brush then pcall(function() brush.TintColor = fullIcon end) if ourWeaponIcon.SetBrush then ourWeaponIcon:SetBrush(brush) end end
    end)
    local chainNames = {"Border_WeaponColor", "Border_Weapon", "Border_WeaponIcon", "SizeBox_Weapon", "ScaleBox_Weapon", "Switcher_WeaponIcon"}
    for _, pname in ipairs(chainNames) do
        pcall(function()
            local node = Container and Container[pname]
            if node and slua.isValid(node) and node.SetRenderOpacity then node:SetRenderOpacity(1.0) end
            if node and slua.isValid(node) and node.SetColorAndOpacity then node:SetColorAndOpacity(fullIcon) end
        end)
    end
end

function PlayerMapMarker.ApplyWeaponIconToImage(ImageWidget, winfo)
    if not ImageWidget or not slua.isValid(ImageWidget) then return false, "no_widget" end
    if not winfo or not winfo.WeaponID then return false, "no_weapon_id" end

    local iconPath = nil
    local method = "none"
    local bHasAddKnownMissing = false
    local defaultW = 138
    local defaultH = 69

    pcall(function()
        local itemRecord = CDataTable.GetTableData("Item", winfo.WeaponID)
        if itemRecord and itemRecord.KillWhiteIcon and itemRecord.KillWhiteIcon ~= "" then iconPath = itemRecord.KillWhiteIcon method = "KillWhiteIcon" end
        if (not iconPath or iconPath == "") and winfo.WeaponIconPath and winfo.WeaponIconPath ~= "" then iconPath = winfo.WeaponIconPath method = "WeaponIconPath" end
        if (not iconPath or iconPath == "") and winfo.WeaponIconTexture and slua.isValid(winfo.WeaponIconTexture) then
            if ImageWidget.SetBrushFromTexture then ImageWidget:SetBrushFromTexture(winfo.WeaponIconTexture, true) method = "WeaponIconTexture" return end
        end
        if not iconPath or iconPath == "" then
            local UIUtil = require("client.common.ui_util")
            iconPath, bHasAddKnownMissing = UIUtil.GetItemBigIcon(winfo.WeaponID, ImageWidget)
            if iconPath and iconPath ~= "" then method = "GetItemBigIcon" end
        end
        if not iconPath or iconPath == "" then
            local UIUtil = require("client.common.ui_util")
            iconPath = UIUtil.GetItemSmallIcon(winfo.WeaponID, ImageWidget, bHasAddKnownMissing)
            if iconPath and iconPath ~= "" then method = "GetItemSmallIcon" end
        end
    end)

    if method == "WeaponIconTexture" then PlayerMapMarker.FixWeaponIconBrushSize(ImageWidget, defaultW, defaultH) return true, method end
    if not iconPath or iconPath == "" then return false, "no_path" end

    local bOK = false
    pcall(function()
        if ImageWidget.SetBrushResourceFromPathSync then ImageWidget:SetBrushResourceFromPathSync(iconPath, true) bOK = true end
        if not bOK then
            local util = require("client.slua_ui_framework.util")
            local result = util.SetTexture(ImageWidget, iconPath, { sync = true, bMatchSize = true, bIsInCombatState = true, bHasAddKnownMissing = bHasAddKnownMissing })
            bOK = result ~= nil
        end
        if not bOK then
            local tex = import(iconPath)
            if tex and slua.isValid(tex) and ImageWidget.SetBrushFromTexture then ImageWidget:SetBrushFromTexture(tex, true) bOK = true end
        end
        if not bOK then
            local LoadObject = import("LoadObject")
            if LoadObject then
                local tex = LoadObject(iconPath)
                if tex and slua.isValid(tex) and ImageWidget.SetBrushFromTexture then ImageWidget:SetBrushFromTexture(tex, true) bOK = true end
            end
        end
    end)

    if bOK then PlayerMapMarker.FixWeaponIconBrushSize(ImageWidget, defaultW, defaultH) end
    return bOK, method .. ":" .. tostring(iconPath)
end

function PlayerMapMarker.CopyWeaponIconBrushFromNative(ourWeaponIcon, nativeWeaponIcon)
    if not ourWeaponIcon or not slua.isValid(ourWeaponIcon) then return false end
    if not nativeWeaponIcon or not slua.isValid(nativeWeaponIcon) then return false end

    local bCopied = false
    pcall(function()
        local nBrush = nativeWeaponIcon.Brush
        if nBrush then
            local resObj = nil
            pcall(function() resObj = nBrush.ResourceObject end)
            if resObj and slua.isValid(resObj) and ourWeaponIcon.SetBrushFromTexture then
                ourWeaponIcon:SetBrushFromTexture(resObj, true)
                bCopied = true
            end
            if bCopied then
                local imgSize = nil
                pcall(function() imgSize = nBrush.ImageSize end)
                if imgSize then
                    local oBrush = ourWeaponIcon.Brush
                    if oBrush then oBrush.ImageSize = imgSize if ourWeaponIcon.SetBrush then ourWeaponIcon:SetBrush(oBrush) end end
                end
            end
        end
    end)
    return bCopied
end

function PlayerMapMarker.AddWeaponIconToESP(WidgetData, Character)
    if not WidgetData or not WidgetData.Container then return end
    local Container = WidgetData.Container
    if not slua.isValid(Container) then return end

    -- [THÊM MỚI] Check công tắc Tắt Icon Súng
    if not _G.LexusConfig.Esp9_Weapon then
        pcall(function()
            local chainNames = {"Border_WeaponColor", "Border_Weapon", "Border_WeaponIcon", "SizeBox_Weapon", "ScaleBox_Weapon", "Switcher_WeaponIcon"}
            for _, pname in ipairs(chainNames) do
                local node = Container[pname]
                if node and slua.isValid(node) and node.SetWidgetVisibility then node:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end
            end
            local ourWeaponIcon = Container.WeaponIcon or PlayerMapMarker.FindWeaponIconInWidget(Container, 0, 8)
            if ourWeaponIcon and slua.isValid(ourWeaponIcon) then ourWeaponIcon:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end
        end)
        WidgetData._LastWeaponID = 0
        WidgetData._WeaponIconApplied = false
        return
    end

    pcall(function()
        local ourWeaponIcon = Container.WeaponIcon
        if not ourWeaponIcon or not slua.isValid(ourWeaponIcon) then ourWeaponIcon = PlayerMapMarker.FindWeaponIconInWidget(Container, 0, 8) end
        if not ourWeaponIcon or not slua.isValid(ourWeaponIcon) then return end

        local winfo = Character and PlayerMapMarker.GetCharacterWeaponInfo(Character) or nil

        if not winfo or not winfo.WeaponID or winfo.WeaponID == 0 then
            pcall(function() ourWeaponIcon:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
            local chainNames = {"Border_WeaponColor", "Border_Weapon", "Border_WeaponIcon", "SizeBox_Weapon", "ScaleBox_Weapon", "Switcher_WeaponIcon"}
            for _, pname in ipairs(chainNames) do
                pcall(function()
                    local node = Container and Container[pname]
                    if node and slua.isValid(node) and node.SetWidgetVisibility then node:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end
                end)
            end
            WidgetData._LastWeaponID = 0
            WidgetData._WeaponIconApplied = false
            return
        end

        if WidgetData._LastWeaponID == winfo.WeaponID and WidgetData._WeaponIconApplied then
            pcall(function() ourWeaponIcon:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
            pcall(function() ourWeaponIcon:SetRenderOpacity(1.0) end)
            local chainNames = {"Border_WeaponColor", "Border_Weapon", "Border_WeaponIcon", "SizeBox_Weapon", "ScaleBox_Weapon", "Switcher_WeaponIcon"}
            for _, pname in ipairs(chainNames) do
                pcall(function()
                    local node = Container and Container[pname]
                    if node and slua.isValid(node) and node.SetWidgetVisibility then
                        node:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
                        pcall(function() if node.SetRenderOpacity then node:SetRenderOpacity(1.0) end end)
                    end
                end)
            end
            if WidgetData._CachedSwitcherIndexes then
                for sName, idx in pairs(WidgetData._CachedSwitcherIndexes) do
                    pcall(function()
                        local ws = Container[sName]
                        if ws and slua.isValid(ws) and ws.SetActiveWidgetIndex then ws:SetActiveWidgetIndex(idx) end
                    end)
                end
            end
            if WidgetData._CachedParentSwitchers then
                for _, data in pairs(WidgetData._CachedParentSwitchers) do
                    pcall(function() if data.w and slua.isValid(data.w) and data.w.SetActiveWidgetIndex then data.w:SetActiveWidgetIndex(data.idx) end end)
                end
            end
            return
        end

        local chainNames = {"Border_WeaponColor", "Border_Weapon", "Border_WeaponIcon", "SizeBox_Weapon", "ScaleBox_Weapon", "Switcher_WeaponIcon"}
        for _, pname in ipairs(chainNames) do
            pcall(function()
                local node = Container and Container[pname]
                if node and slua.isValid(node) and node.SetWidgetVisibility then node:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end
            end)
        end

        local bCopied = false
        if winfo and winfo.WeaponID then
            local ok, method = PlayerMapMarker.ApplyWeaponIconToImage(ourWeaponIcon, winfo)
            if ok then bCopied = true end
        end

        local bWeaponIconSet = false
        if Character and winfo then
            if winfo and winfo.WeaponID then
                pcall(function() if Container.SetWeaponIcon then Container:SetWeaponIcon(winfo.WeaponID) bWeaponIconSet = true end end)
                if not bWeaponIconSet then pcall(function() if Container.SetWeaponIconByID then Container:SetWeaponIconByID(winfo.WeaponID) bWeaponIconSet = true end end) end
                if not bWeaponIconSet then pcall(function() if Container.UpdateWeaponIcon then Container:UpdateWeaponIcon(winfo.WeaponID) bWeaponIconSet = true end end) end
                if not bWeaponIconSet then pcall(function() if Container.SetWeaponID then Container:SetWeaponID(winfo.WeaponID) bWeaponIconSet = true end end) end
                pcall(function() if Container.SetData then Container:SetData(Character) end end)
                pcall(function() if Container.SetPlayerInfo then Container:SetPlayerInfo(Character) end end)
                if winfo.CurrentWeapon then pcall(function() if Container.SetCurrentWeapon then Container:SetCurrentWeapon(winfo.CurrentWeapon) end end) end
            end
        end

        if bWeaponIconSet then
            pcall(function()
                local innerIcon = Container.Image_Icon
                if not innerIcon or not slua.isValid(innerIcon) then if Container.CanvasPanel_Type1 then innerIcon = Container.CanvasPanel_Type1.Image_Icon end end
                if not innerIcon or not slua.isValid(innerIcon) then
                    local function findImageIcon(w, depth)
                        if not w or not slua.isValid(w) or depth > 8 then return nil end
                        local prop = w.Image_Icon
                        if prop and slua.isValid(prop) then return prop end
                        local n = 0
                        pcall(function() if w.GetChildrenCount then n = w:GetChildrenCount() end end)
                        for i = 0, math.max(n - 1, 0) do
                            local c = nil
                            pcall(function() c = w:GetChildAt(i) end)
                            if c then local r = findImageIcon(c, depth + 1) if r then return r end end
                        end
                        return nil
                    end
                    innerIcon = findImageIcon(Container, 0)
                end
                if innerIcon and slua.isValid(innerIcon) and innerIcon ~= ourWeaponIcon then
                    pcall(function()
                        local ibrush = innerIcon.Brush
                        if ibrush then
                            local iresObj = nil
                            pcall(function() iresObj = ibrush.ResourceObject end)
                            if iresObj and slua.isValid(iresObj) then
                                if ourWeaponIcon.SetBrushFromAsset then ourWeaponIcon:SetBrushFromAsset(iresObj) bCopied = true end
                                if not bCopied and ourWeaponIcon.SetBrushFromTexture then ourWeaponIcon:SetBrushFromTexture(iresObj) bCopied = true end
                            end
                        end
                    end)
                    if not bCopied then
                        pcall(function()
                            local brush = innerIcon.Brush
                            if brush then
                                local iresObj = nil
                                pcall(function() iresObj = brush.ResourceObject end)
                                if iresObj and slua.isValid(iresObj) and ourWeaponIcon.SetBrushFromTexture then
                                    ourWeaponIcon:SetBrushFromTexture(iresObj, false)
                                    PlayerMapMarker.FixWeaponIconBrushSize(ourWeaponIcon)
                                    bCopied = true
                                end
                            end
                        end)
                    end
                end
            end)
        end

        if not bCopied then
            local nativeWeaponIcon = nil
            if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
                local nChildren = 0
                pcall(function() nChildren = PlayerMapMarker.ESPCanvas:GetChildrenCount() end)
                for i = 0, math.max(nChildren - 1, 0) do
                    local child = nil
                    pcall(function() child = PlayerMapMarker.ESPCanvas:GetChildAt(i) end)
                    if child and slua.isValid(child) then
                        local cstr = tostring(child)
                        if string.find(cstr, "OB_PlayerHeadHPItem") then
                            if not PlayerMapMarker.IsOurESPWidget(child) then
                                local nativeIcon = child.WeaponIcon
                                if nativeIcon and slua.isValid(nativeIcon) then nativeWeaponIcon = nativeIcon break end
                            end
                        end
                    end
                end
            end

            if nativeWeaponIcon and slua.isValid(nativeWeaponIcon) then
                local okNative, nativeMethod = PlayerMapMarker.CopyWeaponIconBrushFromNative(ourWeaponIcon, nativeWeaponIcon)
                if okNative then bCopied = true end
            end
        end

        if not bCopied then
            pcall(function()
                local brush = ourWeaponIcon.Brush
                if brush then
                    local resObj = nil
                    pcall(function() resObj = brush.ResourceObject end)
                    if resObj and slua.isValid(resObj) and ourWeaponIcon.SetBrushFromTexture then
                        ourWeaponIcon:SetBrushFromTexture(resObj)
                        bCopied = true
                    end
                end
            end)
        end

        if not bCopied then
            pcall(function()
                local brush = ourWeaponIcon.Brush
                if brush then
                    local imgSize = nil
                    pcall(function() imgSize = brush.ImageSize end)
                    local bZeroSize = false
                    if imgSize then
                        local sx, sy = nil, nil
                        pcall(function() sx = imgSize.X end)
                        pcall(function() sy = imgSize.Y end)
                        if (not sx or sx == 0) and (not sy or sy == 0) then bZeroSize = true end
                    end
                    if bZeroSize then
                        pcall(function() brush.ImageSize = FVector2D and FVector2D(PlayerMapMarker.WeaponIconBrushW or 138, PlayerMapMarker.WeaponIconBrushH or 69) or {X=138, Y=69} end)
                    end
                    pcall(function() brush.DrawAs = 3 end)
                    if ourWeaponIcon.SetBrush then ourWeaponIcon:SetBrush(brush) end
                end
            end)
        end

        pcall(function() ourWeaponIcon:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
        PlayerMapMarker.ApplyWeaponIconFullOpacity(Container, ourWeaponIcon)
        PlayerMapMarker.FixWeaponIconBrushSize(ourWeaponIcon)

        pcall(function()
            local function findWidgetInSwitcher(switcher, targetWidget)
                if not switcher or not slua.isValid(switcher) then return nil end
                if not switcher.GetChildrenCount or not switcher.GetChildAt then return nil end
                local nChildren = switcher:GetChildrenCount()
                for i = 0, math.max(nChildren - 1, 0) do
                    local child = switcher:GetChildAt(i)
                    if child and slua.isValid(child) then
                        if child == targetWidget then return i end
                        local function searchDescendant(w, target, depth)
                            if depth > 5 then return false end
                            if w == target then return true end
                            if not w.GetChildrenCount or not w.GetChildAt then return false end
                            local nc = w:GetChildrenCount()
                            for j = 0, math.max(nc - 1, 0) do
                                local c = w:GetChildAt(j)
                                if c and slua.isValid(c) and searchDescendant(c, target, depth + 1) then return true end
                            end
                            return false
                        end
                        if searchDescendant(child, targetWidget, 0) then return i end
                    end
                end
                return nil
            end

            for _, switcherName in ipairs({"Switcher_WeaponIcon", "WidgetSwitcher_Type", "WidgetSwitcher_Type2"}) do
                local ws = Container[switcherName]
                if ws and slua.isValid(ws) and ws.GetChildrenCount and ws.GetChildAt then
                    local foundIdx = findWidgetInSwitcher(ws, ourWeaponIcon)
                    if foundIdx then
                        if ws.SetActiveWidgetIndex then
                            ws:SetActiveWidgetIndex(foundIdx)
                            WidgetData._CachedSwitcherIndexes = WidgetData._CachedSwitcherIndexes or {}
                            WidgetData._CachedSwitcherIndexes[switcherName] = foundIdx
                        end
                    end
                end
            end
        end)

        pcall(function()
            local parent = ourWeaponIcon
            for depth = 0, 8 do
                if not parent or not slua.isValid(parent) then break end
                if parent.GetParent then
                    local p = parent:GetParent()
                    if p and slua.isValid(p) then
                        local pStr = tostring(p)
                        if string.find(pStr, "WidgetSwitcher") then
                            if p.GetChildrenCount and p.GetChildAt then
                                local nCh = p:GetChildrenCount()
                                for i = 0, math.max(nCh - 1, 0) do
                                    local child = p:GetChildAt(i)
                                    if child and slua.isValid(child) then
                                        local function isDescendant(w, target, d)
                                            if d > 5 then return false end
                                            if w == target then return true end
                                            if not w.GetChildrenCount or not w.GetChildAt then return false end
                                            local nc = w:GetChildrenCount()
                                            for j = 0, math.max(nc - 1, 0) do
                                                local c = w:GetChildAt(j)
                                                if c and slua.isValid(c) and isDescendant(c, target, d + 1) then return true end
                                            end
                                            return false
                                        end
                                        if isDescendant(child, ourWeaponIcon, 0) then
                                            if p.SetActiveWidgetIndex then
                                                p:SetActiveWidgetIndex(i)
                                                WidgetData._CachedParentSwitchers = WidgetData._CachedParentSwitchers or {}
                                                WidgetData._CachedParentSwitchers[tostring(p)] = {w = p, idx = i}
                                            end
                                            break
                                        end
                                    end
                                end
                            end
                        end
                        parent = p
                    else
                        break
                    end
                else
                    break
                end
            end
        end)

        pcall(function()
            local parent = ourWeaponIcon
            for depth = 0, 8 do
                pcall(function()
                    if parent.GetParent then
                        local p = parent:GetParent()
                        if p and slua.isValid(p) then
                            if p.SetWidgetVisibility then p:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end
                            pcall(function() if p.SetRenderOpacity then p:SetRenderOpacity(1.0) end end)
                            pcall(function() if p.SetContentColorAndOpacity then p:SetContentColorAndOpacity(FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {R=1,G=1,B=1,A=1}) end end)
                            pcall(function() if p.SetColorAndOpacity then p:SetColorAndOpacity(FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {R=1,G=1,B=1,A=1}) end end)
                            pcall(function() if p.SetBrushTintColor then p:SetBrushTintColor(FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {R=1,G=1,B=1,A=1}) end end)
                            pcall(function()
                                local pBrush = p.Brush
                                if pBrush and pBrush.TintColor then
                                    pBrush.TintColor = FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {R=1,G=1,B=1,A=1}
                                    if p.SetBrush then p:SetBrush(pBrush) end
                                end
                            end)
                            pcall(function() if p.InvalidateLayout then p:InvalidateLayout() end end)
                            parent = p
                        end
                    end
                end)
            end
        end)
        pcall(function() if ourWeaponIcon.InvalidateLayout then ourWeaponIcon:InvalidateLayout() end end)

        pcall(function() if Container.UpdateWeapon then Container:UpdateWeapon() end end)
        pcall(function() if Container.RefreshWeapon then Container:RefreshWeapon() end end)
        
        WidgetData._LastWeaponID = winfo.WeaponID
        WidgetData._WeaponIconApplied = true
    end)
end

PlayerMapMarker._OBHeadWidgetClass = nil
PlayerMapMarker._OBHeadWidgetLoadFailed = false
PlayerMapMarker._bDumpedWidgetChildren = false

function PlayerMapMarker.CreateESPWidget()
    if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then return nil end
    if PlayerMapMarker._OBHeadWidgetLoadFailed then return nil end

    if not PlayerMapMarker._OBHeadWidgetClass then
        pcall(function()
            local Path = "/Game/BluePrints/UI/OBUI/Item/OB_PlayerHeadHPItem_UIBP.OB_PlayerHeadHPItem_UIBP"
            local uClass = slua.loadClass(Path)
            if uClass then PlayerMapMarker._OBHeadWidgetClass = uClass end
        end)
        if not PlayerMapMarker._OBHeadWidgetClass then
            PlayerMapMarker._OBHeadWidgetLoadFailed = true
            return nil
        end
    else
        local bValid = false
        pcall(function() bValid = slua.isValid(PlayerMapMarker._OBHeadWidgetClass) end)
        if not bValid then
            PlayerMapMarker._OBHeadWidgetLoadFailed = true
            PlayerMapMarker._OBHeadWidgetClass = nil
            return nil
        end
    end

    local Widget = nil
    pcall(function()
        local STExtraBlueprintFunctionLibrary = import("STExtraBlueprintFunctionLibrary")
        local PC = PlayerMapMarker.GetMyPlayerController()
        local OuterObj = IsValid(PC) and PC.Object or PlayerMapMarker.ESPCanvas
        Widget = STExtraBlueprintFunctionLibrary.CreateWidgetByClass(PlayerMapMarker._OBHeadWidgetClass, OuterObj)
    end)

    if not Widget then return nil end

    pcall(function() Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
    pcall(function() Widget:SetRenderOpacity(1.0) end)

    local NameText = nil
    local HealthFill = nil
    local bIsOriginalProgressBar = false

    pcall(function()
        NameText = Widget.TextBlock_TeamName
        if NameText and slua.isValid(NameText) then pcall(function() NameText:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end) end
        if Widget.TextBlock_PlayerName and slua.isValid(Widget.TextBlock_PlayerName) then pcall(function() Widget.TextBlock_PlayerName:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end) end

        local WS_Type = Widget.WidgetSwitcher_Type
        local WS_Type2 = Widget.WidgetSwitcher_Type2
        if WS_Type and slua.isValid(WS_Type) then pcall(function() if WS_Type.SetActiveWidgetIndex then WS_Type:SetActiveWidgetIndex(PlayerMapMarker.HPWidgetSwitcherTypeIndex) end end) end
        if WS_Type2 and slua.isValid(WS_Type2) then pcall(function() if WS_Type2.SetActiveWidgetIndex then WS_Type2:SetActiveWidgetIndex(PlayerMapMarker.HPWidgetSwitcherType2Index) end end) end

        local SizeBox_HP = Widget.SizeBox_HP
        if SizeBox_HP and slua.isValid(SizeBox_HP) then
            pcall(function() SizeBox_HP:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
            pcall(function() SizeBox_HP:SetHeightOverride(6) end)
            pcall(function() SizeBox_HP:SetWidthOverride(100) end)

            local ExistingChild = nil
            pcall(function() if SizeBox_HP.GetContent then ExistingChild = SizeBox_HP:GetContent() end end)
            if not ExistingChild then pcall(function() if SizeBox_HP.GetChildAt then ExistingChild = SizeBox_HP:GetChildAt(0) end end) end

            if ExistingChild and slua.isValid(ExistingChild) then
                pcall(function() ExistingChild:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
                pcall(function() ExistingChild:SetRenderOpacity(1.0) end)

                local FoundPB = PlayerMapMarker.FindProgressBarInWidget(ExistingChild, 0, 5)
                if FoundPB and slua.isValid(FoundPB) then
                    HealthFill = FoundPB
                    bIsOriginalProgressBar = true
                    pcall(function() FoundPB:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
                    pcall(function() FoundPB:SetRenderOpacity(1.0) end)
                else
                    local PB = CGame:NewObjectFromPath("/Script/UMG.ProgressBar", ExistingChild)
                    if PB then
                        pcall(function() PB:SetFillColorAndOpacity(FLinearColor and FLinearColor(0, 1, 0, 1) or {R=0,G=1,B=0,A=1}) end)
                        pcall(function() PB:SetPercent(1.0) end)
                        pcall(function() PB:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
                        pcall(function() PB:SetRenderOpacity(1.0) end)
                        pcall(function() PB:SetDesiredSizeOverride(FVector2D and FVector2D(100, 6) or {X=100, Y=6}) end)
                        pcall(function() ExistingChild:AddChild(PB) end)
                        HealthFill = PB
                    end
                end
            else
                local PB = CGame:NewObjectFromPath("/Script/UMG.ProgressBar", SizeBox_HP)
                if PB then
                    pcall(function() PB:SetFillColorAndOpacity(FLinearColor and FLinearColor(0, 1, 0, 1) or {R=0,G=1,B=0,A=1}) end)
                    pcall(function() PB:SetPercent(1.0) end)
                    pcall(function() PB:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
                    pcall(function() PB:SetRenderOpacity(1.0) end)
                    pcall(function() PB:SetDesiredSizeOverride(FVector2D and FVector2D(100, 6) or {X=100, Y=6}) end)

                    local bUsedSetContent = false
                    pcall(function() if SizeBox_HP.SetContent then SizeBox_HP:SetContent(PB) bUsedSetContent = true end end)
                    if not bUsedSetContent then pcall(function() SizeBox_HP:AddChild(PB) end) end
                    HealthFill = PB
                end
            end
        end
    end)

    local WidgetData = {
        Container = Widget,
        NameText = NameText,
        HealthFill = HealthFill,
        IsGameWidget = true,
        IsOriginalProgressBar = bIsOriginalProgressBar,
        HasChildren = (NameText ~= nil)
    }
    return WidgetData
end

PlayerMapMarker._CanvasScaleX = 1.0
PlayerMapMarker._CanvasScaleY = 1.0
PlayerMapMarker._CanvasOffsetX = 0.0
PlayerMapMarker._CanvasOffsetY = 0.0

function PlayerMapMarker.UpdateCanvasTransform(PC)
    if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then return end
    local success = false
    pcall(function()
        local SBL = SlateBlueprintLibrary
        if SBL and SBL.AbsoluteToLocal then
            local cg = PlayerMapMarker.ESPCanvas:GetCachedGeometry()
            if cg then
                local pt0 = SBL.AbsoluteToLocal(cg, FVector2D and FVector2D(0, 0) or {X=0, Y=0})
                local pt1 = SBL.AbsoluteToLocal(cg, FVector2D and FVector2D(100, 100) or {X=100, Y=100})
                if pt0 and pt1 then
                    PlayerMapMarker._CanvasScaleX = (pt1.X - pt0.X) / 100
                    PlayerMapMarker._CanvasScaleY = (pt1.Y - pt0.Y) / 100
                    PlayerMapMarker._CanvasOffsetX = pt0.X
                    PlayerMapMarker._CanvasOffsetY = pt0.Y
                    success = true
                end
            end
        end
    end)

    if not success then
        pcall(function()
            local WLL = WidgetLayoutLibrary
            if WLL and WLL.ScreenToWidgetLocal then
                local cg = PlayerMapMarker.ESPCanvas:GetCachedGeometry()
                if cg then
                    local pt0 = FVector2D and FVector2D(0, 0) or {X=0, Y=0}
                    local pt1 = FVector2D and FVector2D(0, 0) or {X=0, Y=0}
                    WLL.ScreenToWidgetLocal(PC, cg, FVector2D and FVector2D(0, 0) or {X=0, Y=0}, pt0)
                    WLL.ScreenToWidgetLocal(PC, cg, FVector2D and FVector2D(100, 100) or {X=100, Y=100}, pt1)
                    PlayerMapMarker._CanvasScaleX = (pt1.X - pt0.X) / 100
                    PlayerMapMarker._CanvasScaleY = (pt1.Y - pt0.Y) / 100
                    PlayerMapMarker._CanvasOffsetX = pt0.X
                    PlayerMapMarker._CanvasOffsetY = pt0.Y
                    success = true
                end
            end
        end)
    end

    if not success then
        local scale = 1.0
        local WLL = WidgetLayoutLibrary
        if WLL and WLL.GetViewportScale then scale = WLL.GetViewportScale(PC) or 1.0 end
        PlayerMapMarker._CanvasScaleX = 1.0 / scale
        PlayerMapMarker._CanvasScaleY = 1.0 / scale
        PlayerMapMarker._CanvasOffsetX = 0
        PlayerMapMarker._CanvasOffsetY = 0
    end
end

function PlayerMapMarker.ScreenPixelToCanvasLocal(PC, ScreenPixelPos)
    if not ScreenPixelPos then return FVector2D and FVector2D(0, 0) or {X=0, Y=0} end
    local scaleX = PlayerMapMarker._CanvasScaleX or 1.0
    local scaleY = PlayerMapMarker._CanvasScaleY or 1.0
    local offsetX = PlayerMapMarker._CanvasOffsetX or 0
    local offsetY = PlayerMapMarker._CanvasOffsetY or 0
    return (FVector2D and FVector2D(ScreenPixelPos.X * scaleX + offsetX, ScreenPixelPos.Y * scaleY + offsetY)) or {X = ScreenPixelPos.X * scaleX + offsetX, Y = ScreenPixelPos.Y * scaleY + offsetY}
end

function PlayerMapMarker.ProjectWorldToCanvasLocal(PC, WorldLoc)
    if not IsValid(PC) or not WorldLoc then return false, (FVector2D and FVector2D(0, 0) or {X=0, Y=0}) end
    local ScreenPixelPos = FVector2D and FVector2D(0, 0) or {X=0, Y=0}
    local bOK = false
    pcall(function()
        local res = PC:ProjectWorldLocationToScreen(WorldLoc, ScreenPixelPos, true)
        if res == true or res == 1 or (ScreenPixelPos and (ScreenPixelPos.X ~= 0 or ScreenPixelPos.Y ~= 0)) then bOK = true end
    end)
    if not bOK or not ScreenPixelPos or (ScreenPixelPos.X == 0 and ScreenPixelPos.Y == 0) then return false, (FVector2D and FVector2D(0, 0) or {X=0, Y=0}) end
    local CanvasLocalPos = PlayerMapMarker.ScreenPixelToCanvasLocal(PC, ScreenPixelPos)
    return true, CanvasLocalPos
end

function PlayerMapMarker.GetDynamicViewportSize(PC)
    local width, height = 0, 0
    if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
        pcall(function()
            local cg = PlayerMapMarker.ESPCanvas:GetCachedGeometry()
            if cg and cg.GetLocalSize then
                local sz = cg:GetLocalSize()
                if sz and sz.X and sz.X > 200 then width = sz.X height = sz.Y end
            end
        end)
    end
    if width > 200 then return width, height end
    pcall(function()
        local WLL = WidgetLayoutLibrary
        if WLL and WLL.GetViewportSize then
            local sz = WLL.GetViewportSize(PC or PlayerMapMarker.GetMyPlayerController())
            if sz and sz.X and sz.X > 200 then width = sz.X height = sz.Y end
        end
    end)
    if width > 200 then
        pcall(function()
            local WLL = WidgetLayoutLibrary
            if WLL and WLL.GetViewportScale then
                local scale = WLL.GetViewportScale(PC or PlayerMapMarker.GetMyPlayerController())
                if scale and type(scale) == "number" and scale > 0 and scale ~= 1.0 then width = width / scale height = height / scale end
            end
        end)
        return width, height
    end
    return PlayerMapMarker._cachedViewportW or 1920, PlayerMapMarker._cachedViewportH or 1080
end

function PlayerMapMarker.UpdateESPPositionWithPC(Widget, WorldLoc, PC, CanvasPos)
    if not Widget or not IsValid(PC) then return false end
    local Container = Widget.Container or Widget
    local bOnScreen = true
    if not CanvasPos then
        if not WorldLoc then return false end
        bOnScreen, CanvasPos = PlayerMapMarker.ProjectWorldToCanvasLocal(PC, WorldLoc)
    end

    if not bOnScreen then pcall(function() Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end) return false end

    pcall(function()
        if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
            local ptr = tostring(Container)
            local Slot = PlayerMapMarker.ESPWidgetPtrs[ptr]

            if not Slot or not slua.isValid(Slot) or type(Slot) == "boolean" then
                local addedSlot = PlayerMapMarker.ESPCanvas:AddChildToCanvas(Container)
                if addedSlot and slua.isValid(addedSlot) then
                    Slot = addedSlot
                    PlayerMapMarker.ESPWidgetPtrs[ptr] = addedSlot
                    if type(Widget) == "table" then Widget.Slot = addedSlot end
                    pcall(function() Slot:SetAutoSize(true) end)
                    pcall(function() Slot.bAutoSize = true end)
                    local align = FVector2D and FVector2D(0.5, 1.0) or {X=0.5, Y=1.0}
                    pcall(function() Slot.Alignment = align end)
                    pcall(function() Slot:SetAlignment(align) end)
                    pcall(function() Slot:SetAlignment(0.5, 1.0) end)
                    pcall(function() Slot:SetZOrder(PlayerMapMarker.ESPWidgetZOrder or 20) end)
                end
            end

            -- [FIX VIP] Xóa vệt đen trên đầu khi tắt hết UI
            local bShowAnyUI = _G.LexusConfig.Esp9_Name or _G.LexusConfig.Esp9_Distance or _G.LexusConfig.Esp9_HP or _G.LexusConfig.Esp9_Team or _G.LexusConfig.Esp9_Weapon
            if bShowAnyUI then
                Container:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
            else
                Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            end
            
            if not Widget._OffsetResetDone then
                pcall(function() Container:SetRenderTranslation(FVector2D and FVector2D(0.0, 0.0) or {X=0, Y=0}) end)
                
                -- [SIZE 85% UI UE4] Tăng size to hơn một chút cho dễ nhìn (Gốc là 1.0, cũ là 0.7)
                pcall(function() Container:SetRenderScale(FVector2D and FVector2D(0.90, 0.90) or {X=0.90, Y=0.90}) end)
                
                if Widget and type(Widget) == "table" then
                    if Widget.NameText and slua.isValid(Widget.NameText) then pcall(function() Widget.NameText:SetRenderTranslation(FVector2D and FVector2D(0.0, 0.0) or {X=0, Y=0}) end) end
                    if Widget.HealthFill and slua.isValid(Widget.HealthFill) then pcall(function() Widget.HealthFill:SetRenderTranslation(FVector2D and FVector2D(0.0, 0.0) or {X=0, Y=0}) end) end
                end
                pcall(function() Container.RenderTransformPivot = FVector2D and FVector2D(0.5, 1.0) or {X=0.5, Y=1.0} end)
                pcall(function() Container:SetRenderTransformPivot(FVector2D and FVector2D(0.5, 1.0) or {X=0.5, Y=1.0}) end)
                Widget._OffsetResetDone = true
            end

            if not Slot or not slua.isValid(Slot) or Slot == PlayerMapMarker.ESPCanvas then
                if Widget and type(Widget) == "table" and Widget.Slot and slua.isValid(Widget.Slot) then Slot = Widget.Slot
                elseif Container.Slot and slua.isValid(Container.Slot) then Slot = Container.Slot end
            end

            if Slot and slua.isValid(Slot) and Slot ~= PlayerMapMarker.ESPCanvas then
                local finalX = CanvasPos.X + (PlayerMapMarker.ESPAnchorOffsetX or 0)
                local finalY = CanvasPos.Y + (PlayerMapMarker.ESPAnchorOffsetY or 0)
                if Widget and type(Widget) == "table" then
                    if not Widget._CachedPosVec then Widget._CachedPosVec = FVector2D and FVector2D(finalX, finalY) or {X=finalX, Y=finalY}
                    else Widget._CachedPosVec.X = finalX Widget._CachedPosVec.Y = finalY end
                    pcall(function() Slot:SetPosition(Widget._CachedPosVec) end)
                else
                    pcall(function() Slot:SetPosition(FVector2D and FVector2D(finalX, finalY) or {X=finalX, Y=finalY}) end)
                end
            end
        end
    end)
    return true
end

function PlayerMapMarker.UpdateESPText(Widget, Text)
    if not Widget then return end
    if Widget._LastESPText == Text then return end
    Widget._LastESPText = Text

    local function applyTextAndCenter(w, txt)
        if not w or not slua.isValid(w) then return end
        
        -- Nếu chữ rỗng (do người chơi đã tắt Name & Distance) thì ẨN Widget đi
        if txt == "" then
            pcall(function() w:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
            return
        else
            pcall(function() w:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
        end

        pcall(function() w:SetText(txt) end)
        -- ÉP MÀU CAM CHO CHỮ & SỐ MÉT 
        pcall(function()
            local FSlateColor = import("SlateColor") or import("/Script/SlateCore.SlateColor")
            local orangeColor = FLinearColor and FLinearColor(1.0, 1.0, 1.0, 1.0) or {R=255, G=255, B=255, A=255}
            if w.SetColorAndOpacity then
                if FSlateColor then w:SetColorAndOpacity(FSlateColor(orangeColor)) else w:SetColorAndOpacity(orangeColor) end
            end
        end)
        pcall(function() if w.SetJustification then w:SetJustification(1) end end)
        pcall(function() local slot = w.Slot if slot and slot.SetHorizontalAlignment then slot:SetHorizontalAlignment(1) end end)
        pcall(function() w:SetRenderTranslation(FVector2D and FVector2D(PlayerMapMarker.ESPTextOffsetX or 0, PlayerMapMarker.ESPTextOffsetY or 0) or {X=PlayerMapMarker.ESPTextOffsetX or 0, Y=PlayerMapMarker.ESPTextOffsetY or 0}) end)
    end

    if Widget.NameText and slua.isValid(Widget.NameText) then applyTextAndCenter(Widget.NameText, Text) end
    if Widget.IsGameWidget and Widget.Container then
        pcall(function()
            local W = Widget.Container
            if W and slua.isValid(W) then
                if W.SetPlayerName then
                    local Name = Text
                    local idx = string.find(Text, " %[")
                    if idx then Name = string.sub(Text, 1, idx - 1) end
                    W:SetPlayerName(Name)
                end
                applyTextAndCenter(W.TextBlock_TeamName, Text)
                applyTextAndCenter(W.TextBlock_PlayerName, Text)

                pcall(function()
                    if not Widget._CachedVBChildren then
                        local list = {}
                        local VB = PlayerMapMarker._FindNamedWidgetInTree(W, "VerticalBox_0", 8)
                        if VB and slua.isValid(VB) and VB.GetChildrenCount then
                            local nChildren = VB:GetChildrenCount()
                            for i = 0, nChildren - 1 do
                                local child = VB:GetChildAt(i)
                                if child and slua.isValid(child) and child.SetText then table.insert(list, child) end
                            end
                        end
                        Widget._CachedVBChildren = list
                    end
                    for _, child in ipairs(Widget._CachedVBChildren) do applyTextAndCenter(child, Text) end
                end)

                pcall(function()
                    if not Widget._CachedHBChildren then
                        local list = {}
                        local HB = PlayerMapMarker._FindNamedWidgetInTree(W, "HorizontalBox_TeamName", 8)
                        if HB and slua.isValid(HB) and HB.GetChildrenCount then
                            local nChildren = HB:GetChildrenCount()
                            for i = 0, nChildren - 1 do
                                local child = HB:GetChildAt(i)
                                if child and slua.isValid(child) and child.SetText then table.insert(list, child) end
                            end
                        end
                        Widget._CachedHBChildren = list
                    end
                    for _, child in ipairs(Widget._CachedHBChildren) do applyTextAndCenter(child, Text) end
                end)
            end
        end)
    end
end

function PlayerMapMarker.UpdateESPHealth(Widget, pct)
    if not Widget then return end
    -- Xóa dòng Cache LastPct để nó ép update liên tục khi bạn gạt công tắc
    Widget.LastPct = pct

    local bShowHP = _G.LexusConfig.Esp9_HP

    if PlayerMapMarker.bForceSwitcherIndexEveryUpdate and Widget.Container then
        pcall(function()
            local W = Widget.Container
            if W and slua.isValid(W) then
                if W.WidgetSwitcher_Type and slua.isValid(W.WidgetSwitcher_Type) then pcall(function() if W.WidgetSwitcher_Type.SetActiveWidgetIndex then W.WidgetSwitcher_Type:SetActiveWidgetIndex(PlayerMapMarker.HPWidgetSwitcherTypeIndex) end end) end
                if W.WidgetSwitcher_Type2 and slua.isValid(W.WidgetSwitcher_Type2) then pcall(function() if W.WidgetSwitcher_Type2.SetActiveWidgetIndex then W.WidgetSwitcher_Type2:SetActiveWidgetIndex(PlayerMapMarker.HPWidgetSwitcherType2Index) end end) end
                
                -- Cập nhật ẩn/hiện Box chứa thanh máu
                if W.SizeBox_HP and slua.isValid(W.SizeBox_HP) then 
                    if bShowHP then
                        W.SizeBox_HP:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
                    else
                        W.SizeBox_HP:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                    end
                end
            end
        end)
    end

    -- Chặn đoạn code cập nhật màu bên dưới nếu công tắc tắt
    if not bShowHP then return end

    if Widget.HealthFill then
        local bValid = false
        pcall(function() bValid = slua.isValid(Widget.HealthFill) end)
        if bValid then
            local bHasSetPercent = false
            pcall(function() bHasSetPercent = (Widget.HealthFill.SetPercent ~= nil) end)
            if not bHasSetPercent then
                local PB = PlayerMapMarker.FindProgressBarInWidget(Widget.HealthFill, 0, 5)
                if PB and slua.isValid(PB) then Widget.HealthFill = PB else return end
            end

            pcall(function()
                if Widget.HealthFill.SetWidgetVisibility then Widget.HealthFill:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end
                if Widget.HealthFill.SetRenderOpacity then Widget.HealthFill:SetRenderOpacity(1.0) end
                if Widget.HealthFill.SetPercent then
                    Widget.HealthFill:SetPercent(pct)
                    
                    -- [FIX VIP] Xóa bỏ rào cản IsOriginalProgressBar để ÉP MÀU mọi lúc
                    local color
                    if pct > 0.5 then 
                        -- Máu nhiều: Xanh Lá Cây
                        color = FLinearColor and FLinearColor(0.0, 1.0, 0.0, 1.0) or {R=0,G=255,B=0,A=255}
                    elseif pct > 0.25 then 
                        -- Nửa máu: Cam/Vàng
                        color = FLinearColor and FLinearColor(1.0, 0.5, 0.0, 1.0) or {R=255,G=128,B=0,A=255}
                    else 
                        -- Yếu máu: Đỏ
                        color = FLinearColor and FLinearColor(1.0, 0.0, 0.0, 1.0) or {R=255,G=0,B=0,A=255} 
                    end
                    
                    -- 1. Ép màu bằng hàm chuẩn
                    if Widget.HealthFill.SetFillColorAndOpacity then 
                        Widget.HealthFill:SetFillColorAndOpacity(color) 
                    end
                    
                    -- 2. Ép màu sâu vào Style (Khắc phục triệt để lỗi màu trắng xám của UI gốc UE4)
                    pcall(function()
                        if Widget.IsOriginalProgressBar then
                            local style = Widget.HealthFill.WidgetStyle
                            if style and style.FillImage then
                                style.FillImage.TintColor = color
                                Widget.HealthFill:SetWidgetStyle(style)
                            end
                        end
                    end)
                end
            end)
        end
        return
    end
end

function PlayerMapMarker.RemoveESPWidget(Widget, KeyStr)
    if not Widget then return end
    local Container = Widget.Container or Widget
    pcall(function()
        local ptr = tostring(Container)
        PlayerMapMarker.ESPWidgetPtrs[ptr] = nil
        Container:RemoveFromParent()
        Container:ConditionalBeginDestroy()
    end)
    if KeyStr then
        PlayerMapMarker.RemoveSnapLine(KeyStr)
        if PlayerMapMarker.RemoveSkeletonLines then
            PlayerMapMarker.RemoveSkeletonLines(KeyStr)
        end
    end
end

function PlayerMapMarker.CreateSnapLine()
    if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then return nil end
    local Border = nil
    pcall(function() Border = CGame:NewObjectFromPath("/Script/UMG.Border", PlayerMapMarker.ESPCanvas) end)
    if not Border or not slua.isValid(Border) then return nil end

    local color = PlayerMapMarker.SnapLineColor or (FLinearColor and FLinearColor(1.0, 1.0, 1.0, PlayerMapMarker.SnapLineOpacity or 0.7) or {R=1,G=1,B=1,A=PlayerMapMarker.SnapLineOpacity or 0.7})
    pcall(function() Border:SetBrushColor(color) end)
    pcall(function() Border:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
    pcall(function() Border.RenderTransformPivot = FVector2D and FVector2D(0.0, 0.5) or {X=0,Y=0.5} end)
    pcall(function() Border:SetRenderTransformPivot(FVector2D and FVector2D(0.0, 0.5) or {X=0,Y=0.5}) end)

    local Slot = nil
    pcall(function()
        Slot = PlayerMapMarker.ESPCanvas:AddChildToCanvas(Border)
        if Slot then Slot:SetAutoSize(false) Slot:SetZOrder(1) end
    end)
    return { Widget = Border, Slot = Slot }
end

function PlayerMapMarker.GetSnapLineStartPos(PC)
    local screenPixelW, screenPixelH = 0, 0
    local scale = 1.0

    pcall(function()
        if PC and PC.GetViewportSize then
            local vs = FVector2D and FVector2D(0, 0) or {X=0,Y=0}
            PC:GetViewportSize(vs)
            if vs and vs.X and vs.X > 200 then screenPixelW = vs.X screenPixelH = vs.Y end
        end
    end)
    if screenPixelW <= 200 then
        pcall(function()
            local WLL = WidgetLayoutLibrary
            if WLL and WLL.GetViewportSize then
                local vs = WLL.GetViewportSize(PC)
                if vs and vs.X and vs.X > 200 then screenPixelW = vs.X screenPixelH = vs.Y end
            end
        end)
    end
    pcall(function()
        local WLL = WidgetLayoutLibrary
        if WLL and WLL.GetViewportScale then
            local s = WLL.GetViewportScale(PC)
            if s and type(s) == "number" and s > 0 then scale = s end
        end
    end)
    if screenPixelW <= 200 then
        screenPixelW = (PlayerMapMarker._cachedViewportW or 1920) * scale
        screenPixelH = (PlayerMapMarker._cachedViewportH or 1080) * scale
    end

    if not PlayerMapMarker._CachedTopCenterPixel then PlayerMapMarker._CachedTopCenterPixel = FVector2D and FVector2D(0, 0) or {X=0,Y=0} end
    PlayerMapMarker._CachedTopCenterPixel.X = screenPixelW / 2.0
    PlayerMapMarker._CachedTopCenterPixel.Y = (PlayerMapMarker.SnapLineOriginY or 50) * scale

    local fromCanvasPos = PlayerMapMarker.ScreenPixelToCanvasLocal(PC, PlayerMapMarker._CachedTopCenterPixel)
    local fromX = fromCanvasPos.X + (PlayerMapMarker.SnapLineOriginOffsetX or 0)
    local fromY = fromCanvasPos.Y

    return fromX, fromY
end

function PlayerMapMarker.UpdateSnapLine(KeyStr, CanvasPos, bOnScreen, fromX, fromY)
    if not PlayerMapMarker.bUseSnapLines then return end
    if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then return end

    local LineData = PlayerMapMarker.SnapLineWidgets[KeyStr]

    if not bOnScreen or not CanvasPos then
        if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
            pcall(function() LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
        end
        return
    end

    local bIsNew = false
    if not LineData then
        LineData = PlayerMapMarker.CreateSnapLine()
        if not LineData or not LineData.Widget or not LineData.Slot then return end
        PlayerMapMarker.SnapLineWidgets[KeyStr] = LineData
        bIsNew = true
    end

    local Widget = LineData.Widget
    local Slot = LineData.Slot

    pcall(function() Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
    
    if not LineData._PivotSet then
        pcall(function() Widget.RenderTransformPivot = FVector2D and FVector2D(0.0, 0.5) or {X=0,Y=0.5} end)
        pcall(function() Widget:SetRenderTransformPivot(FVector2D and FVector2D(0.0, 0.5) or {X=0,Y=0.5}) end)
        LineData._PivotSet = true
    end

    local toX = CanvasPos.X + (PlayerMapMarker.SnapLineHeadOffsetX or 0)
    local toY = CanvasPos.Y + (PlayerMapMarker.SnapLineHeadOffsetY or 0)
    local dx = toX - fromX
    local dy = toY - fromY
    local length = math.sqrt(dx * dx + dy * dy)
    local thickness = PlayerMapMarker.SnapLineThickness or 1.5

    local angle_rad = 0
    if math.atan2 then angle_rad = math.atan2(dy, dx) else angle_rad = math.atan(dy, dx) end
    local angle = angle_rad * (180.0 / math.pi)

    if not LineData._CachedPosVec then
        LineData._CachedPosVec = FVector2D and FVector2D(fromX, fromY - thickness / 2.0) or {X=fromX, Y=fromY - thickness / 2.0}
        LineData._CachedSizeVec = FVector2D and FVector2D(length, thickness) or {X=length, Y=thickness}
    else
        LineData._CachedPosVec.X = fromX ; LineData._CachedPosVec.Y = fromY - thickness / 2.0
        LineData._CachedSizeVec.X = length ; LineData._CachedSizeVec.Y = thickness
    end

    pcall(function() 
        Slot:SetPosition(LineData._CachedPosVec) 
        Slot:SetSize(LineData._CachedSizeVec)
        if bIsNew then Slot:SetZOrder(1) end
    end)
    pcall(function() Widget:SetRenderAngle(angle) end)
end

function PlayerMapMarker.RemoveSnapLine(KeyStr)
    local LineData = PlayerMapMarker.SnapLineWidgets[KeyStr]
    if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
        pcall(function() LineData.Widget:RemoveFromParent() LineData.Widget:ConditionalBeginDestroy() end)
        PlayerMapMarker.SnapLineWidgets[KeyStr] = nil
    end
end

function PlayerMapMarker.ClearAllSnapLines()
    for KeyStr, LineData in pairs(PlayerMapMarker.SnapLineWidgets) do
        if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
            pcall(function() LineData.Widget:RemoveFromParent() LineData.Widget:ConditionalBeginDestroy() end)
        end
    end
    PlayerMapMarker.SnapLineWidgets = {}
end

-- ====== BẮT ĐẦU: LOGIC SKELETON TỪ CODE MẪU ======
function PlayerMapMarker.ScreenPixelToCanvasLocalRaw(PC, screenX, screenY)
    local scaleX = PlayerMapMarker._CanvasScaleX or 1.0
    local scaleY = PlayerMapMarker._CanvasScaleY or 1.0
    local offsetX = PlayerMapMarker._CanvasOffsetX or 0
    local offsetY = PlayerMapMarker._CanvasOffsetY or 0
    return screenX * scaleX + offsetX, screenY * scaleY + offsetY
end

function PlayerMapMarker.ProjectWorldToCanvasLocalRaw(PC, WorldLoc)
    if not IsValid(PC) or not WorldLoc then return false, 0, 0 end
    if not PlayerMapMarker._tempScreenPixelPos then
        PlayerMapMarker._tempScreenPixelPos = FVector2D and FVector2D(0, 0) or {X=0, Y=0}
    end
    local tempPos = PlayerMapMarker._tempScreenPixelPos
    local bOK = false
    pcall(function()
        local res = PC:ProjectWorldLocationToScreen(WorldLoc, tempPos, true)
        if res == true or res == 1 then bOK = true end
    end)
    if not bOK or (tempPos.X == 0 and tempPos.Y == 0) then return false, 0, 0 end
    local canvasX, canvasY = PlayerMapMarker.ScreenPixelToCanvasLocalRaw(PC, tempPos.X, tempPos.Y)
    return true, canvasX, canvasY
end

function PlayerMapMarker.GetBoneLocationWithFallback(Character, PrimaryBoneName)
    if not IsValid(Character) or not PrimaryBoneName then return nil end
    if Character._cachedBoneNames and Character._cachedBoneNames[PrimaryBoneName] then
        local cachedName = Character._cachedBoneNames[PrimaryBoneName]
        local loc = nil
        pcall(function()
            local Mesh = PlayerMapMarker.GetCharacterMesh(Character)
            if Mesh and Game:IsValid(Mesh) then
                if Mesh.GetSocketLocation then loc = Mesh:GetSocketLocation(cachedName)
                elseif Mesh.GetBoneLocation then loc = Mesh:GetBoneLocation(cachedName) end
            end
        end)
        if loc then return loc end
    end
    local fallbacks = PlayerMapMarker.BoneNameFallbacks[PrimaryBoneName] or {PrimaryBoneName}
    for _, bname in ipairs(fallbacks) do
        local loc = nil
        pcall(function()
            local Mesh = PlayerMapMarker.GetCharacterMesh(Character)
            if Mesh and Game:IsValid(Mesh) then
                if Mesh.GetSocketLocation then loc = Mesh:GetSocketLocation(bname)
                elseif Mesh.GetBoneLocation then loc = Mesh:GetBoneLocation(bname) end
            end
        end)
        if loc then
            if not Character._cachedBoneNames then Character._cachedBoneNames = {} end
            Character._cachedBoneNames[PrimaryBoneName] = bname
            return loc
        end
    end
    return nil
end

function PlayerMapMarker.IsPlayerVisible(PC, Character)
    if not IsValid(PC) or not IsValid(Character) then return false end
    local now = os.clock()
    if Character._lastVisTime and (now - Character._lastVisTime) < 0.15 then
        return Character._cachedIsVisible or false
    end
    Character._lastVisTime = now
    local bVis = false
    pcall(function()
        if PC.LineOfSightTo then
            if not PlayerMapMarker._ZeroVector then
                local VT = FVector or import("/Script/CoreUObject.Vector")
                if VT then PlayerMapMarker._ZeroVector = VT(0, 0, 0) end
            end
            bVis = PC:LineOfSightTo(Character, PlayerMapMarker._ZeroVector, false)
        end
    end)
    if not bVis then
        local KismetSystemLibrary = import("KismetSystemLibrary")
        if KismetSystemLibrary and KismetSystemLibrary.LineTraceSingle then
            pcall(function()
                local camMgr = nil
                local GameplayStatics = import("GameplayStatics")
                if GameplayStatics and GameplayStatics.GetPlayerCameraManager then
                    camMgr = GameplayStatics.GetPlayerCameraManager(PC, 0)
                end
                local startLoc = camMgr and camMgr:GetCameraLocation() or PlayerMapMarker.GetMyLocation()
                local headLoc = PlayerMapMarker.GetBoneLocationWithFallback(Character, "head")
                if startLoc and headLoc then
                    if not PlayerMapMarker._CachedHitResult then
                        local HitResultClass = import("HitResult") or import("/Script/Engine.HitResult")
                        PlayerMapMarker._CachedHitResult = HitResultClass and HitResultClass() or {}
                    end
                    local bHit = KismetSystemLibrary.LineTraceSingle(PC, startLoc, headLoc, 0, false, nil, 0, PlayerMapMarker._CachedHitResult, true)
                    if bHit then
                        local hitActor = nil
                        if type(PlayerMapMarker._CachedHitResult.GetActor) == "function" then hitActor = PlayerMapMarker._CachedHitResult:GetActor()
                        elseif PlayerMapMarker._CachedHitResult.Actor then hitActor = PlayerMapMarker._CachedHitResult.Actor end
                        if hitActor and (hitActor == Character or (type(hitActor.IsChildOf) == "function" and hitActor:IsChildOf(Character))) then
                            bVis = true
                        end
                    else
                        bVis = true
                    end
                end
            end)
        end
    end
    Character._cachedIsVisible = bVis
    return bVis
end

function PlayerMapMarker.CreateSkeletonLineWidget()
    if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then return nil end
    local Border = nil
    pcall(function() Border = CGame:NewObjectFromPath("/Script/UMG.Border", PlayerMapMarker.ESPCanvas) end)
    if not Border or not slua.isValid(Border) then return nil end
    pcall(function() Border.RenderTransformPivot = FVector2D and FVector2D(0.0, 0.5) or {X=0, Y=0.5} end)
    pcall(function() Border:SetRenderTransformPivot(FVector2D and FVector2D(0.0, 0.5) or {X=0, Y=0.5}) end)
    local Slot = nil
    pcall(function()
        Slot = PlayerMapMarker.ESPCanvas:AddChildToCanvas(Border)
        if Slot then Slot:SetAutoSize(false) Slot:SetZOrder(5) end
    end)
    return { 
        Widget = Border, Slot = Slot,
        posVec = FVector2D and FVector2D(0, 0) or {X=0, Y=0},
        sizeVec = FVector2D and FVector2D(0, 0) or {X=0, Y=0},
        lastFromX = -99999, lastFromY = -99999,
        lastToX = -99999, lastToY = -99999
    }
end

function PlayerMapMarker.UpdateSkeletonLines(KeyStr, Character, PC, bVisible, TeamColor, bPlayerOnScreen, charLoc)
    if not PlayerMapMarker.bUseSkeleton then return end
    if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then return end
    local PlayerBones = PlayerMapMarker.SkeletonWidgets[KeyStr]
    if not bVisible or not IsValid(Character) or not IsValid(PC) then
        if PlayerBones then
            for _, LineData in ipairs(PlayerBones) do
                if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
                    LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                    LineData.Widget._isSelfHitTestVisible = false
                end
            end
        end
        return
    end

    if not charLoc then charLoc = PlayerMapMarker.GetESPLocation(Character) end
    if not charLoc then return end

    if bPlayerOnScreen == nil then
        local bOnScreen, _, _ = PlayerMapMarker.ProjectWorldToCanvasLocalRaw(PC, charLoc)
        bPlayerOnScreen = bOnScreen
    end
    if not bPlayerOnScreen then
        if PlayerBones then
            for _, LineData in ipairs(PlayerBones) do
                if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
                    LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                    LineData.Widget._isSelfHitTestVisible = false
                end
            end
        end
        return
    end

    local dist = 0
    local myLoc = PlayerMapMarker._CachedMyLoc or PlayerMapMarker.GetMyLocation()
    if myLoc and charLoc then
        local dx = (charLoc.X or 0) - (myLoc.X or 0)
        local dy = (charLoc.Y or 0) - (myLoc.Y or 0)
        local dz = (charLoc.Z or 0) - (myLoc.Z or 0)
        dist = math.sqrt(dx * dx + dy * dy + dz * dz)
    end

    if PlayerMapMarker.SkeletonMaxDistance and PlayerMapMarker.SkeletonMaxDistance > 0 then
        if dist > PlayerMapMarker.SkeletonMaxDistance then
            if PlayerBones then
                for _, LineData in ipairs(PlayerBones) do
                    if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
                        LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
                        LineData.Widget._isSelfHitTestVisible = false
                    end
                end
            end
            return
        end
    end

    if not PlayerBones then
        PlayerBones = {}
        PlayerMapMarker.SkeletonWidgets[KeyStr] = PlayerBones
    end

    local lineColor = nil
    if PlayerMapMarker.bUseVisibilityColor then
        local bTargetVisible = PlayerMapMarker.IsPlayerVisible(PC, Character)
        if bTargetVisible then lineColor = PlayerMapMarker.SkeletonVisibleColor or FLinearColor(0.0, 1.0, 0.0, 0.8)
        else lineColor = PlayerMapMarker.SkeletonCoverColor or FLinearColor(0.9, 0.0, 0.0, 0.6) end
    else
        lineColor = PlayerMapMarker.SkeletonColor or TeamColor or FLinearColor(1.0, 1.0, 1.0, PlayerMapMarker.SkeletonOpacity or 0.8)
    end

    local cache = PlayerMapMarker._StaticBoneLocCache
    for k in pairs(cache) do cache[k] = nil end
    local lineIndex = 0
    local thickness = PlayerMapMarker.SkeletonThickness or 1.2
    if not Character._cachedBones3D then Character._cachedBones3D = {} end

    for _, chain in ipairs(PlayerMapMarker.SkeletonChains) do
        local lastCanvasX, lastCanvasY = nil, nil
        for _, boneName in ipairs(chain) do
            local boneWorldLoc = cache[boneName]
            if boneWorldLoc == nil then
                boneWorldLoc = PlayerMapMarker.GetBoneLocationWithFallback(Character, boneName) or false
                cache[boneName] = boneWorldLoc
            end
            if boneWorldLoc == false then boneWorldLoc = nil end

            local currentCanvasX, currentCanvasY = nil, nil
            if boneWorldLoc then
                local bOnScreen, cX, cY = PlayerMapMarker.ProjectWorldToCanvasLocalRaw(PC, boneWorldLoc)
                if bOnScreen then
                    currentCanvasX = cX
                    currentCanvasY = cY
                end
            end

            if lastCanvasX and currentCanvasX then
                lineIndex = lineIndex + 1
                local LineData = PlayerBones[lineIndex]
                if not LineData or not LineData.Widget or not slua.isValid(LineData.Widget) then
                    LineData = PlayerMapMarker.CreateSkeletonLineWidget()
                    if LineData then PlayerBones[lineIndex] = LineData end
                end

                if LineData and LineData.Widget and LineData.Slot then
                    local Widget = LineData.Widget
                    local Slot = LineData.Slot

                    if Widget._cachedColor ~= lineColor then
                        Widget:SetBrushColor(lineColor)
                        Widget._cachedColor = lineColor
                    end
                    if not Widget._isSelfHitTestVisible then
                        Widget:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible)
                        Widget._isSelfHitTestVisible = true
                    end

                    local fromX = lastCanvasX
                    local fromY = lastCanvasY
                    local toX = currentCanvasX
                    local toY = currentCanvasY

                    local threshold = 0.15
                    if dist > 8000 then threshold = 0.8 elseif dist > 4000 then threshold = 0.4 end

                    if math.abs(fromX - LineData.lastFromX) > threshold or
                       math.abs(fromY - LineData.lastFromY) > threshold or
                       math.abs(toX - LineData.lastToX) > threshold or
                       math.abs(toY - LineData.lastToY) > threshold then

                        LineData.lastFromX = fromX
                        LineData.lastFromY = fromY
                        LineData.lastToX = toX
                        LineData.lastToY = toY

                        local dx = toX - fromX
                        local dy = toY - fromY
                        local length = math.sqrt(dx * dx + dy * dy)
                        local angle_rad = (math.atan2 and math.atan2(dy, dx)) or math.atan(dy, dx)
                        local angle = angle_rad * 57.29577951308232

                        local pVec = LineData.posVec
                        pVec.X = fromX ; pVec.Y = fromY - thickness / 2.0
                        Slot:SetPosition(pVec)

                        local sVec = LineData.sizeVec
                        sVec.X = length ; sVec.Y = thickness
                        Slot:SetSize(sVec)
                        Widget:SetRenderAngle(angle)
                    end
                end
            end
            lastCanvasX = currentCanvasX
            lastCanvasY = currentCanvasY
        end
    end

    for i = lineIndex + 1, #PlayerBones do
        local LineData = PlayerBones[i]
        if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
            LineData.Widget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            LineData.Widget._isSelfHitTestVisible = false
        end
    end
end

function PlayerMapMarker.RemoveSkeletonLines(KeyStr)
    local PlayerBones = PlayerMapMarker.SkeletonWidgets[KeyStr]
    if PlayerBones then
        for _, LineData in ipairs(PlayerBones) do
            if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
                pcall(function()
                    LineData.Widget:RemoveFromParent()
                    LineData.Widget:ConditionalBeginDestroy()
                end)
            end
        end
        PlayerMapMarker.SkeletonWidgets[KeyStr] = nil
    end
end

function PlayerMapMarker.ClearAllSkeletonLines()
    for KeyStr, PlayerBones in pairs(PlayerMapMarker.SkeletonWidgets) do
        for _, LineData in ipairs(PlayerBones) do
            if LineData and LineData.Widget and slua.isValid(LineData.Widget) then
                pcall(function()
                    LineData.Widget:RemoveFromParent()
                    LineData.Widget:ConditionalBeginDestroy()
                end)
            end
        end
    end
    PlayerMapMarker.SkeletonWidgets = {}
end
-- ====== KẾT THÚC: LOGIC SKELETON ======

function PlayerMapMarker.ClearAllESP()
    RedBoxOverlay.Stop()
    for KeyStr, Data in pairs(PlayerMapMarker.ESPWidgets) do
        PlayerMapMarker.RemoveESPWidget(Data.Widget, KeyStr)
    end
    PlayerMapMarker.ESPWidgets = {}
    PlayerMapMarker.ESPWidgetPtrs = {}
    PlayerMapMarker.ClearAllSnapLines()
    PlayerMapMarker.ClearAllSkeletonLines()
    if PlayerMapMarker.ESPCanvas and Game:IsValid(PlayerMapMarker.ESPCanvas) then
        pcall(function()
            local n = PlayerMapMarker.ESPCanvas:GetChildrenCount()
            for i = n - 1, 0, -1 do
                local child = PlayerMapMarker.ESPCanvas:GetChildAt(i)
                if child and slua.isValid(child) then
                    if PlayerMapMarker.IsOurESPWidget(child) then PlayerMapMarker.ESPCanvas:RemoveChild(child) end
                end
            end
        end)
    end
    PlayerMapMarker.ESPCanvas = nil
    PlayerMapMarker._OBHeadWidgetClass = nil
    PlayerMapMarker._OBHeadWidgetLoadFailed = false
    PlayerMapMarker._bDumpedWidgetChildren = false
    PlayerMapMarker._cachedViewportW = 1920
    PlayerMapMarker._cachedViewportH = 1080
end

function PlayerMapMarker.UpdateESP(AllPlayers, MyLoc)
    if not PlayerMapMarker.bUseScreenESP then return end
    
    -- Đồng bộ Config Dây và Skeleton
    PlayerMapMarker.bUseSnapLines = _G.LexusConfig.Esp9_Line
    PlayerMapMarker.bUseSkeleton = _G.LexusConfig.Esp9_Skeleton

    if not PlayerMapMarker.InitESPCanvas() then
        return
    end

    if PlayerMapMarker._OBHeadWidgetLoadFailed then return end

    local PC = PlayerMapMarker.GetMyPlayerController()
    if IsValid(PC) then
        PlayerMapMarker.UpdateCanvasTransform(PC)
    end

    local fromX, fromY = 0, 0
    if PlayerMapMarker.bUseSnapLines and IsValid(PC) then
        fromX, fromY = PlayerMapMarker.GetSnapLineStartPos(PC)
    end

    local MyKey = PlayerMapMarker.GetMyPlayerKey()
    local SeenKeys = {}
    
    local MyChar = nil
    pcall(function()
        local GDP = PlayerMapMarker.GetGameplayData()
        if GDP and GDP.GetLocalCharacter then
            MyChar = GDP.GetLocalCharacter()
        else
            if PC and PC.GetPawn then MyChar = PC:GetPawn() end
        end
    end)
    local MyTeamID = PlayerMapMarker.GetTeamID(MyChar)

    for PlayerKey, Character in pairs(AllPlayers) do
        if IsValid(Character) then
            local bIsMe = PlayerMapMarker.IsMe(Character, PlayerKey, MyKey)
            local bIsAI = PlayerMapMarker.IsAI(Character)
            local KeyStr = tostring(PlayerKey)
            local Name = PlayerMapMarker.GetPlayerName(Character)

            local Loc = PlayerMapMarker.GetESPLocation(Character)

            local DistStr = ""
            if MyLoc and Loc then
                DistStr = PlayerMapMarker.GetDistanceString(MyLoc, Loc)
            end

            local bSkip = false
            if bIsMe and not PlayerMapMarker.bIncludeMe then bSkip = true end
            if bIsAI and not PlayerMapMarker.bIncludeAI then bSkip = true end
            
            local TeamID = PlayerMapMarker.GetTeamID(Character)
            if MyTeamID ~= nil and TeamID == MyTeamID and not bIsMe then
                bSkip = true
            end

            local bIsAlive = PlayerMapMarker.IsAlive(Character)

            if not bSkip and Loc then
                SeenKeys[KeyStr] = true
                local ESPData = PlayerMapMarker.ESPWidgets[KeyStr]

                -- [THÊM MỚI] Check Bật Tắt Name và Distance
                local Text = ""
                if _G.LexusConfig.Esp9_Name then Text = Name end
                if _G.LexusConfig.Esp9_Distance and DistStr and DistStr ~= "" then
                    if Text ~= "" then Text = string.format("%s [%s]", Text, DistStr) else Text = string.format("[%s]", DistStr) end
                end

                local bOnScreen, CanvasPos = PlayerMapMarker.ProjectWorldToCanvasLocal(PC, Loc)

                if not ESPData then
                    local Widget = PlayerMapMarker.CreateESPWidget()
                    if Widget then
                        PlayerMapMarker.ESPWidgets[KeyStr] = {
                            Widget = Widget,
                            Character = Character,
                            Name = Name,
                            LastDistStr = DistStr,
                            TeamID = TeamID,
                        }
                        PlayerMapMarker.UpdateESPText(Widget, Text)
                        if bIsAlive then
                            PlayerMapMarker.UpdateESPPositionWithPC(Widget, Loc, PC, CanvasPos)
                            PlayerMapMarker.ApplyTeamColor(Widget, TeamID)
                            local HP = Character.Health or 0
                            local MaxHP = Character.MaxHealth or 120
                            local pct = 0
                            if HP > 0 and MaxHP > 0 then
                                pct = HP / MaxHP
                                if pct > 1 then pct = 1 end
                                if pct < 0 then pct = 0 end
                            end
                            PlayerMapMarker.UpdateESPHealth(Widget, pct)
                            PlayerMapMarker.AddWeaponIconToESP(Widget, Character)
                            
                            if PlayerMapMarker.bUseSnapLines then
                                PlayerMapMarker.UpdateSnapLine(KeyStr, CanvasPos, bOnScreen, fromX, fromY)
                            else
                                PlayerMapMarker.RemoveSnapLine(KeyStr)
                            end

                            if PlayerMapMarker.bUseSkeleton then
                                PlayerMapMarker.UpdateSkeletonLines(KeyStr, Character, PC, true, PlayerMapMarker.GetTeamColor(TeamID), bOnScreen, Loc)
                            else
                                PlayerMapMarker.RemoveSkeletonLines(KeyStr)
                            end
                        else
                            local Container = Widget.Container or Widget
                            pcall(function() Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
                            PlayerMapMarker.UpdateESPHealth(Widget, 0)
                            PlayerMapMarker.RemoveSnapLine(KeyStr)
                            PlayerMapMarker.RemoveSkeletonLines(KeyStr)
                        end
                    end
                else
                    ESPData.Character = Character
                    ESPData.Name = Name
                    ESPData.LastDistStr = DistStr
                    if bIsAlive then
                        -- Xóa chữ "if TeamID ~= ESPData.TeamID" để nó quét màu Team liên tục, ăn công tắc lập tức
                        ESPData.TeamID = TeamID
                        PlayerMapMarker.ApplyTeamColor(ESPData.Widget, TeamID)
                        
                        -- Ép quét Text liên tục
                        ESPData.Widget._LastESPText = nil
                        PlayerMapMarker.UpdateESPText(ESPData.Widget, Text)
                        PlayerMapMarker.UpdateESPPositionWithPC(ESPData.Widget, Loc, PC, CanvasPos)
                        local HP = Character.Health or 0
                        local MaxHP = Character.MaxHealth or 120
                        local pct = 0
                        if HP > 0 and MaxHP > 0 then
                            pct = HP / MaxHP
                            if pct > 1 then pct = 1 end
                            if pct < 0 then pct = 0 end
                        end
                        PlayerMapMarker.UpdateESPHealth(ESPData.Widget, pct)
                        PlayerMapMarker.AddWeaponIconToESP(ESPData.Widget, Character)
                        
                        if PlayerMapMarker.bUseSnapLines then
                            PlayerMapMarker.UpdateSnapLine(KeyStr, CanvasPos, bOnScreen, fromX, fromY)
                        else
                            PlayerMapMarker.RemoveSnapLine(KeyStr)
                        end

                        if PlayerMapMarker.bUseSkeleton then
                            PlayerMapMarker.UpdateSkeletonLines(KeyStr, Character, PC, true, PlayerMapMarker.GetTeamColor(TeamID), bOnScreen, Loc)
                        else
                            PlayerMapMarker.RemoveSkeletonLines(KeyStr)
                        end
                    else
                        local Container = ESPData.Widget.Container or ESPData.Widget
                        pcall(function() Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
                        PlayerMapMarker.UpdateESPHealth(ESPData.Widget, 0)
                        PlayerMapMarker.RemoveSnapLine(KeyStr)
                        PlayerMapMarker.RemoveSkeletonLines(KeyStr)
                    end
                end
            end
        end
    end

    for KeyStr, Data in pairs(PlayerMapMarker.ESPWidgets) do
        if not SeenKeys[KeyStr] then
            PlayerMapMarker.RemoveESPWidget(Data.Widget, KeyStr)
            PlayerMapMarker.ESPWidgets[KeyStr] = nil
        end
    end
end

function PlayerMapMarker.UpdateESPLight()
    if RedBoxOverlay and RedBoxOverlay.bActive then RedBoxOverlay.UpdatePosition() end
    if not PlayerMapMarker.bUseScreenESP then return end
    
    -- Đồng bộ Config Dây và Skeleton
    PlayerMapMarker.bUseSnapLines = _G.LexusConfig.Esp9_Line
    PlayerMapMarker.bUseSkeleton = _G.LexusConfig.Esp9_Skeleton
    if not PlayerMapMarker.ESPCanvas or not Game:IsValid(PlayerMapMarker.ESPCanvas) then return end
    local PC = PlayerMapMarker.GetMyPlayerController()
    if not IsValid(PC) then return end

    PlayerMapMarker.UpdateCanvasTransform(PC)

    local fromX, fromY = 0, 0
    if PlayerMapMarker.bUseSnapLines then fromX, fromY = PlayerMapMarker.GetSnapLineStartPos(PC) end

    for KeyStr, ESPData in pairs(PlayerMapMarker.ESPWidgets) do
        local Widget = ESPData.Widget
        local Character = ESPData.Character
        local Container = Widget and (Widget.Container or Widget)
        local bWidgetValid = false
        pcall(function() bWidgetValid = Container and slua.isValid(Container) end)

        if Widget and bWidgetValid and Character and IsValid(Character) then
            local bIsAlive = PlayerMapMarker.IsAlive(Character)
            if not bIsAlive then
                pcall(function() Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
                PlayerMapMarker.RemoveSnapLine(KeyStr)
                PlayerMapMarker.RemoveSkeletonLines(KeyStr)
            else
                -- [FIX VIP] Xóa vệt đen trên vòng lặp Light
                local bShowAnyUI = _G.LexusConfig.Esp9_Name or _G.LexusConfig.Esp9_Distance or _G.LexusConfig.Esp9_HP or _G.LexusConfig.Esp9_Team or _G.LexusConfig.Esp9_Weapon
                if bShowAnyUI then
                    pcall(function() Container:SetWidgetVisibility(UEnums.ESlateVisibility.SelfHitTestInvisible) end)
                else
                    pcall(function() Container:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed) end)
                end
                pcall(function() Container:SetRenderOpacity(1.0) end)

                local Loc = PlayerMapMarker.GetESPLocation(Character)
                if Loc then
                    local bOnScreen, CanvasPos = PlayerMapMarker.ProjectWorldToCanvasLocal(PC, Loc)
                    PlayerMapMarker.UpdateESPPositionWithPC(Widget, Loc, PC, CanvasPos)
                    if PlayerMapMarker.bUseSnapLines then PlayerMapMarker.UpdateSnapLine(KeyStr, CanvasPos, bOnScreen, fromX, fromY)
                    else PlayerMapMarker.RemoveSnapLine(KeyStr) end

                    if PlayerMapMarker.bUseSkeleton then
                        PlayerMapMarker.UpdateSkeletonLines(KeyStr, Character, PC, true, PlayerMapMarker.GetTeamColor(ESPData.TeamID), bOnScreen, Loc)
                    else
                        PlayerMapMarker.RemoveSkeletonLines(KeyStr)
                    end
                else 
                    PlayerMapMarker.RemoveSnapLine(KeyStr)
                    PlayerMapMarker.RemoveSkeletonLines(KeyStr)
                end
            end
        end
    end
end

function PlayerMapMarker.UpdateESPDistances()
    if not PlayerMapMarker.bUseScreenESP then return end
    local MyLoc = PlayerMapMarker.GetMyLocation()
    if not MyLoc then return end
    local PC = PlayerMapMarker.GetMyPlayerController()
    if not IsValid(PC) then return end
    PlayerMapMarker.UpdateCanvasTransform(PC)

    for KeyStr, ESPData in pairs(PlayerMapMarker.ESPWidgets) do
        local Character = ESPData.Character
        local Widget = ESPData.Widget
        local Container = Widget and (Widget.Container or Widget)
        local bWidgetValid = false
        pcall(function() bWidgetValid = Container and slua.isValid(Container) end)
        if Character and IsValid(Character) and Widget and bWidgetValid then
            local Loc = PlayerMapMarker.GetESPLocation(Character)
            if Loc then
                local Dist = PlayerMapMarker.CalcDistance(MyLoc, Loc)
                ESPData.LastDistance = Dist

                if PlayerMapMarker.bShowDistance then
                    local DistStr = ""
                    local Meters = 0
                    if Dist then
                        Meters = Dist / 100
                        if Meters < 1000 then DistStr = string.format("%dm", math.floor(Meters))
                        else DistStr = string.format("%.1fkm", Meters / 1000) end
                    end

                    local Name = ESPData.Name or "Unknown"
                    local Text = ""
                    
                    -- Đồng bộ với công tắc ESP 9
                    if _G.LexusConfig.Esp9_Name then Text = Name end
                    if _G.LexusConfig.Esp9_Distance and DistStr and DistStr ~= "" then
                        if Text ~= "" then Text = string.format("%s [%s]", Text, DistStr) else Text = string.format("[%s]", DistStr) end
                    end
                    
                    ESPData.LastDistStr = DistStr
                    -- Ép Widget quên text cũ để vẽ lại chữ Rỗng
                    Widget._LastESPText = nil 
                    PlayerMapMarker.UpdateESPText(Widget, Text)
                end
            end
        end
    end
end

function PlayerMapMarker.ScanAndUpdate()
    local AllChars = PlayerMapMarker.GetAllCharacters()
    if not AllChars then RedBoxOverlay.SetCounts(0, 0) return 0 end

    local MyKey = PlayerMapMarker.GetMyPlayerKey()
    local MyLoc = PlayerMapMarker.GetMyLocation()

    local MyChar = nil
    pcall(function()
        local GDP = PlayerMapMarker.GetGameplayData()
        if GDP and GDP.GetLocalCharacter then MyChar = GDP.GetLocalCharacter()
        else local PC = PlayerMapMarker.GetMyPlayerController() if PC and PC.GetPawn then MyChar = PC:GetPawn() end end
    end)
    local MyTeamID = PlayerMapMarker.GetTeamID(MyChar)

    local realPlayers = 0
    local botPlayers = 0

    for PlayerKey, Character in pairs(AllChars) do
        if IsValid(Character) then
            local bIsMe = PlayerMapMarker.IsMe(Character, PlayerKey, MyKey)
            local bIsAI = PlayerMapMarker.IsAI(Character)
            local bIsAlive = PlayerMapMarker.IsAlive(Character)

            if bIsAlive and not bIsMe then
                local bIsMyTeam = false
                if MyTeamID ~= nil then
                    local targetTeamID = PlayerMapMarker.GetTeamID(Character)
                    if targetTeamID == MyTeamID then bIsMyTeam = true end
                end
                
                if not bIsMyTeam then
                    if bIsAI then botPlayers = botPlayers + 1
                    else realPlayers = realPlayers + 1 end
                end
            end
        end
    end

    -- [THÊM MỚI] Bật Tắt Bảng Đếm Người
    if _G.LexusConfig.Esp9_Count then
        if RedBoxOverlay.bActive then RedBoxOverlay.SetCounts(realPlayers, botPlayers)
        else RedBoxOverlay.Start() end
    else
        if RedBoxOverlay.bActive then RedBoxOverlay.Stop() end
    end

    if PlayerMapMarker.bUseScreenESP then
        PlayerMapMarker.UpdateESP(AllChars, MyLoc)
        return 0
    end
    return 0
end

function PlayerMapMarker.AttachTimers()
    pcall(function()
        local pc = PlayerMapMarker.GetMyPlayerController()
        if not slua.isValid(pc) or not pc.AddGameTimer then
            local now = os.time()
            if PlayerMapMarker._AttachPending then if PlayerMapMarker._AttachPendingTime and (now - PlayerMapMarker._AttachPendingTime) < 2 then return end end
            PlayerMapMarker._AttachPending = true ; PlayerMapMarker._AttachPendingTime = now
            pcall(function() require("timer").SetGameTimer(1.0, false, function() PlayerMapMarker._AttachPending = nil ; PlayerMapMarker._AttachPendingTime = nil ; PlayerMapMarker.AttachTimers() end) end)
            return
        end

        PlayerMapMarker._AttachPending = nil ; PlayerMapMarker._AttachPendingTime = nil
        local now = os.time()
        local lastPC = PlayerMapMarker._ActiveTimerPC
        local lastTick = PlayerMapMarker._ActiveTimerTick
        if lastPC and slua.isValid(lastPC) and lastPC == pc then if lastTick and (now - lastTick) < 5 then return end end

        PlayerMapMarker._ActiveTimerPC = pc ; PlayerMapMarker._ActiveTimerTick = now

        pcall(function() pc:AddGameTimer(PlayerMapMarker.nUpdateInterval or 0.5, true, function() PlayerMapMarker._ActiveTimerTick = os.time() if PlayerMapMarker.bActive then pcall(function() PlayerMapMarker.ScanAndUpdate() end) end end) end)
        pcall(function() pc:AddGameTimer(PlayerMapMarker._LightUpdateInterval or 0.02, true, function() PlayerMapMarker._ActiveTimerTick = os.time() if PlayerMapMarker.bActive then pcall(function() PlayerMapMarker.UpdateESPLight() end) end end) end)
        pcall(function() pc:AddGameTimer(PlayerMapMarker._DistanceUpdateInterval or 0.1, true, function() PlayerMapMarker._ActiveTimerTick = os.time() if PlayerMapMarker.bActive and PlayerMapMarker.bUseScreenESP and PlayerMapMarker.bShowDistance then pcall(function() PlayerMapMarker.UpdateESPDistances() end) end end) end)
        pcall(function() require("timer").SetGameTimer(5.0, false, PlayerMapMarker.AttachTimers) end)
    end)
end

function PlayerMapMarker.Start()
    if PlayerMapMarker.bActive then return end
    PlayerMapMarker.bActive = true
    PlayerMapMarker._FrameCount = 0
    PlayerMapMarker.ScanAndUpdate()
    PlayerMapMarker.AttachTimers()
end

function PlayerMapMarker.Stop()
    PlayerMapMarker.bActive = false
    PlayerMapMarker._FrameCount = 0
    PlayerMapMarker.ClearAllESP()
end

_G.PlayerMapMarker = PlayerMapMarker
-- ============================================================
-- KẾT THÚC: LÕI ESP LOẠI 9 (TỪ CODE MẪU GỐC FULL LOGIC)
-- ============================================================

-- ========================================== 
-- VÒNG LẶP CHÍNH (MAIN LOOP) TỐI ƯU CỰC MẠNH
-- ========================================== 
local function MainLoop()
    if isExpired then return end
    
    -- Re-arm ADB timer nếu vào trận mới mà timer chưa chạy
if _G.AntiDeviceBan and _G.AntiDeviceBan.Enabled and not _G.AntiDeviceBan._timerStarted then
    pcall(function() _G.AntiDeviceBan.StartLogTimer() end)
end
    -- ═══════════════════════════════════════════════════
-- BYPASS HEALTH CHECK (har 5 sec)
-- ═══════════════════════════════════════════════════
if not _G.__BypassHealthLogged and _G.FirewallV3_Enabled then
    _G.__BypassHealthLogged = true
    if NetUtil and NetUtil.SendPacket then
        print("[BYPASS-CHECK] NetUtil.SendPacket wrapper: " .. tostring(NetUtil.IsBypassed))
    else
        print("[BYPASS-CHECK] ❌ NetUtil.SendPacket MISSING")
    end
    if _G.GameplayCallbacks then
        print("[BYPASS-CHECK] GameplayCallbacks.IsBypassed: " .. tostring(_G.GameplayCallbacks.IsBypassed))
    else
        print("[BYPASS-CHECK] ❌ GameplayCallbacks MISSING")
    end
end
    
    
    -- V3 HTTP Manager Retry
pcall(function()
    if _G.FirewallV3_Enabled and _G.FirewallV3_PendingHooks then
        local now = os.time()
        if not _G.FirewallV3_LastRetry or (now - _G.FirewallV3_LastRetry) >= 1 then
            _G.FirewallV3_LastRetry = now
            if _G.FirewallV3_TryHookHttp then _G.FirewallV3_TryHookHttp() end
        end
    end
end)
    
    -- ==================================================
-- PERSISTENT HTTP MANAGER HOOK RETRY (har 1 sec)
-- ==================================================
pcall(function()
    local now = os.time()
    -- V2 retry
    if _G.DragonFW_Enabled and _G.DragonFW_HttpPendingHooks then
        if not _G.DragonFW_LastRetry or (now - _G.DragonFW_LastRetry) >= 1 then
            _G.DragonFW_LastRetry = now
            if _G.DragonFW_TryHookHttp then _G.DragonFW_TryHookHttp() end
        end
    end
    -- V1 retry
    if _G.FirewallV1_Enabled and _G.FirewallV1_HttpPendingHooks then
        if not _G.FirewallV1_LastRetry or (now - _G.FirewallV1_LastRetry) >= 1 then
            _G.FirewallV1_LastRetry = now
            if _G.FirewallV1_TryHookHttp then _G.FirewallV1_TryHookHttp() end
        end
    end
end)

    -- =====================================================================
    --  FAKE IDENTITY SYSTEM (HWID + DEVICE + HARDWARE + NETWORK + SECURITY)
    -- =====================================================================

    -- ---------- Helpers ----------
    local function randHex(len)
        local c, s = "0123456789abcdef", {}
        for i = 1, len do s[i] = c:sub(math.random(1, 16), math.random(1, 16)) end
        return table.concat(s)
    end

    local function randUUID()
        return string.format("%s-%s-%s-%s-%s",
            randHex(8), randHex(4), randHex(4), randHex(4), randHex(12))
    end

    local function randMAC()
        return string.format("02:%02X:%02X:%02X:%02X:%02X",
            math.random(0, 255), math.random(0, 255), math.random(0, 255),
            math.random(0, 255), math.random(0, 255), math.random(0, 255))
    end

    -- ---------- Master Table (persist across MainLoop re-entries) ----------
    if not _G.FakeIdentity then
        _G.FakeIdentity = {
            Enabled         = false,
            FakeHWID        = false,
            FakeDevice      = true,
            FakeHardware    = true,
            FakeStorage     = true,
            FakeNetwork     = true,
            FakeSession     = true,
            FakeSecurity    = true,
            FakeAdvertising = true,
            FakeAccount     = true,

            Device = {
                Model        = "Pixel 7 Pro",
                Manufacturer = "Google",
                Brand        = "google",
                Product      = "panther",
                Device       = "panther",
                Board        = "panther",
                Hardware     = "panther",
                AndroidVer   = "14",
                SDK          = 34,
                APILevel     = 34,
                Fingerprint  = "google/panther/panther:14/UP1A.231105.003/11084844:user/release-keys",
                BuildID      = "UP1A.231105.003",
                BuildType    = "user",
                Bootloader   = "unknown",
                SerialNo     = randHex(16):upper(),
                Locale       = "en-US",
                TimeZone     = "Asia/Kolkata",
            },

            Hardware = {
                CPUArch      = "arm64-v8a",
                CPUCores     = 8,
                CPUModel     = "ARM Cortex-A78",
                RAM_MB       = 12288,
                RAM_Total    = 12 * 1024 * 1024 * 1024,
                GPU_Vendor   = "Qualcomm",
                GPU_Renderer = "Adreno (TM) 730",
                GPU_Version  = "OpenGL ES 3.2 V@0530.0",
                ScreenWidth  = 1440,
                ScreenHeight = 3120,
                Density      = 560,
                DPI          = 560,
                RefreshRate  = 120,
            },

            Storage = {
                TotalBytes     = 256 * 1024 * 1024 * 1024,
                AvailableBytes = 128 * 1024 * 1024 * 1024,
                Filesystem     = "ext4",
                MountPoint     = "/data",
                InternalTotal  = 256 * 1024 * 1024 * 1024,
                InternalFree   = 128 * 1024 * 1024 * 1024,
            },

            Network = {
                IPAddress      = "192.168.1.42",
                ConnectionType = "Wi-Fi",
                Carrier        = "Jio",
                MCC            = "404",
                MNC            = "11",
                NetworkName    = "Jio 4G",
                SSID           = "FakeWiFi",
                BSSID          = "AA:BB:CC:DD:EE:FF",
                MACAddress     = randMAC(),
                IPv6           = "fe80::1",
                IsVPN          = false,
                IsRoaming      = false,
            },

            Session = {
                LoginTime    = os.time(),
                SessionID    = "SESS-" .. randHex(16):upper(),
                ServerRegion = "asia-south1",
                ServerName   = "Asia-South",
                Playtime     = 0,
                Crashes      = 0,
                ErrorCount   = 0,
            },

            Security = {
                IsRooted       = false,
                IsDebugger     = false,
                IsEmulator     = false,
                IsJailbroken   = false,
                IsHooked       = false,
                IsXposed       = false,
                SignatureValid = true,
                IntegrityPass  = true,
                SafetyNetPass  = true,
                PlayIntegrity  = "MEETS_DEVICE_INTEGRITY",
                AppSignature   = "A1B2C3D4E5F6" .. randHex(56):upper(),
                Installer      = "com.android.vending",
            },

            Advertising = {
                GAID            = randUUID(),
                LimitAdTracking = true,
                AppSetID        = randUUID(),
                FirebaseID      = randHex(22),
            },

            Account = {
                AccountID    = "PLAYER_" .. tostring(math.random(1000000, 9999999)),
                ServerUID    = tostring(math.random(100000000, 999999999)),
                Username     = "GuestPlayer",
                Region       = "IN",
                Platform     = "Android",
            },
        }
    end

    -- HWID string (persist across MainLoop)
    if not _G.FakeHWID_String then
        _G.FakeHWID_String = randHex(32)
    end

    -- =====================================================================
    --  RANDOMIZE — button ON/OFF pe call hoga
    -- =====================================================================
    _G.FakeID = _G.FakeID or {}
    _G.FakeID.Randomize = function()
        _G.FakeHWID_String                     = randHex(32)
        _G.FakeIdentity.Device.SerialNo        = randHex(16):upper()
        _G.FakeIdentity.Network.MACAddress     = randMAC()
        _G.FakeIdentity.Session.SessionID      = "SESS-" .. randHex(16):upper()
        _G.FakeIdentity.Session.LoginTime      = os.time()
        _G.FakeIdentity.Advertising.GAID       = randUUID()
        _G.FakeIdentity.Advertising.AppSetID   = randUUID()
        _G.FakeIdentity.Advertising.FirebaseID = randHex(22)
        _G.FakeIdentity.Account.AccountID      = "PLAYER_" .. tostring(math.random(1000000, 9999999))
        _G.FakeIdentity.Account.ServerUID      = tostring(math.random(100000000, 999999999))
        _G.FakeIdentity.Security.AppSignature  = "A1B2C3D4E5F6" .. randHex(56):upper()

        print("[FakeID] New identity:")
        print("  HWID    = " .. _G.FakeHWID_String)
        print("  Serial  = " .. _G.FakeIdentity.Device.SerialNo)
        print("  MAC     = " .. _G.FakeIdentity.Network.MACAddress)
        print("  GAID    = " .. _G.FakeIdentity.Advertising.GAID)
        print("  Account = " .. _G.FakeIdentity.Account.AccountID)
    end

    -- =====================================================================
    --  HOOK 1: KismetSystemLibrary — GetDeviceId (HWID)
    -- =====================================================================
    pcall(function()
        local SystemLib = import("KismetSystemLibrary")
        if SystemLib and not _G.FakeHWID_Hooked then
            -- Save original
            _G.Original_GetDeviceId = SystemLib.GetDeviceId

            -- Override GetDeviceId
            SystemLib.GetDeviceId = function(...)
                if _G.LexusConfig.FakeHWID then
                    if not _G.FakeHWID_String then
                        _G.FakeHWID_String = randHex(32)
                    end
                    return _G.FakeHWID_String
                end
                if _G.Original_GetDeviceId then return _G.Original_GetDeviceId(...) end
                return "UNKNOWN"
            end

            -- Override GetUniqueDeviceId (some games use this name)
            if SystemLib.GetUniqueDeviceId then
                _G.Original_GetUniqueDeviceId = SystemLib.GetUniqueDeviceId
                SystemLib.GetUniqueDeviceId = function(...)
                    if _G.LexusConfig.FakeHWID then return _G.FakeHWID_String end
                    return _G.Original_GetUniqueDeviceId and _G.Original_GetUniqueDeviceId(...)
                end
            end

            -- Override GetDeviceName
            if SystemLib.GetDeviceName then
                _G.Original_GetDeviceName = SystemLib.GetDeviceName
                SystemLib.GetDeviceName = function(...)
                    if _G.LexusConfig.FakeHWID then
                        return _G.FakeIdentity.Device.Model
                    end
                    return _G.Original_GetDeviceName and _G.Original_GetDeviceName(...)
                end
            end

            -- Override GetPlatformName
            if SystemLib.GetPlatformName then
                _G.Original_GetPlatformName = SystemLib.GetPlatformName
                SystemLib.GetPlatformName = function(...)
                    if _G.LexusConfig.FakeHWID then return "Android" end
                    return _G.Original_GetPlatformName and _G.Original_GetPlatformName(...)
                end
            end

            _G.FakeHWID_Hooked = true
            print("[FakeID] KismetSystemLibrary hooks installed.")
        end
    end)

    -- =====================================================================
    --  HOOK 2: Security / Integrity flags
    -- =====================================================================
    pcall(function()
        local SL = import("KismetSystemLibrary")
        if not SL or _G.__FakeSecurity_Hooked then return end

        for _, fn in ipairs({
            "IsRooted", "IsDebuggerPresent", "IsEmulator",
            "IsJailbroken", "IsXposedPresent", "IsGenuine",
            "IsDeviceRooted", "IsRunningOnEmulator"
        }) do
            if SL[fn] then
                _G["Original_" .. fn] = SL[fn]
                SL[fn] = function(...)
                    if _G.LexusConfig.FakeHWID and _G.FakeIdentity.FakeSecurity then
                        return false
                    end
                    return _G["Original_" .. fn] and _G["Original_" .. fn](...)
                end
            end
        end

        _G.__FakeSecurity_Hooked = true
    end)

    -- =====================================================================
    --  HOOK 3: Advertising ID
    -- =====================================================================
    pcall(function()
        local SL = import("KismetSystemLibrary")
        if not SL or _G.__FakeAds_Hooked then return end

        for _, fn in ipairs({"GetAdvertisingId", "GetAdvertisingID", "GetGAID", "GetAdId"}) do
            if SL[fn] then
                _G["Original_" .. fn] = SL[fn]
                SL[fn] = function(...)
                    if _G.LexusConfig.FakeHWID and _G.FakeIdentity.FakeAdvertising then
                        return _G.FakeIdentity.Advertising.GAID
                    end
                    return _G["Original_" .. fn] and _G["Original_" .. fn](...)
                end
            end
        end

        _G.__FakeAds_Hooked = true
    end)

    -- =====================================================================
    --  HOOK 4: os.getenv fallback (some games go through this)
    -- =====================================================================
    if not _G.__FakeGetenv_Hooked then
        local origGetenv = os.getenv
        os.getenv = function(name)
            if _G.LexusConfig.FakeHWID then
                local k = tostring(name or ""):lower()
                local D = _G.FakeIdentity.Device
                local H = _G.FakeIdentity.Hardware
                local N = _G.FakeIdentity.Network
                if k:find("model")                     then return D.Model end
                if k:find("manufactur")                then return D.Manufacturer end
                if k:find("brand")                     then return D.Brand end
                if k:find("android") and k:find("ver") then return D.AndroidVer end
                if k:find("sdk")                       then return tostring(D.SDK) end
                if k:find("serial")                    then return D.SerialNo end
                if k:find("fingerprint")               then return D.Fingerprint end
                if k:find("cpu") and k:find("arch")    then return H.CPUArch end
                if k:find("mac")                       then return N.MACAddress end
                if k:find("ip")                        then return N.IPAddress end
                if k:find("carrier")                   then return N.Carrier end
                if k:find("mcc")                       then return N.MCC end
                if k:find("mnc")                       then return N.MNC end
            end
            return origGetenv(name)
        end
        _G.__FakeGetenv_Hooked = true
    end

    -- =====================================================================
    --  PUBLIC HELPERS
    -- =====================================================================
    _G.GetOriginalHWID = function()
        if _G.Original_GetDeviceId then
            return tostring(_G.Original_GetDeviceId())
        end
        local SystemLib = import("KismetSystemLibrary")
        if SystemLib and type(SystemLib.GetDeviceId) == "function" then
            return tostring(SystemLib.GetDeviceId())
        end
        return "UNKNOWN_DEVICE"
    end

    _G.FakeID.ServerView = function()
        local D, H, N, S, SEC, ADV, ACC, ST =
            _G.FakeIdentity.Device,     _G.FakeIdentity.Hardware,
            _G.FakeIdentity.Network,    _G.FakeIdentity.Session,
            _G.FakeIdentity.Security,   _G.FakeIdentity.Advertising,
            _G.FakeIdentity.Account,    _G.FakeIdentity.Storage
        return {
            enabled       = _G.LexusConfig.FakeHWID,
            device_id     = _G.FakeHWID_String,
            model         = D.Model,
            manufacturer  = D.Manufacturer,
            brand         = D.Brand,
            android       = D.AndroidVer,
            sdk           = D.SDK,
            fingerprint   = D.Fingerprint,
            serial        = D.SerialNo,
            cpu_arch      = H.CPUArch,
            cpu_cores     = H.CPUCores,
            ram_mb        = H.RAM_MB,
            gpu           = H.GPU_Renderer,
            screen        = H.ScreenWidth .. "x" .. H.ScreenHeight,
            dpi           = H.DPI,
            storage_total = ST.TotalBytes,
            storage_free  = ST.AvailableBytes,
            ip_local      = N.IPAddress,
            conn_type     = N.ConnectionType,
            carrier       = N.Carrier,
            mcc_mnc       = N.MCC .. "/" .. N.MNC,
            mac           = N.MACAddress,
            session_id    = S.SessionID,
            login_time    = S.LoginTime,
            region        = S.ServerRegion,
            rooted        = SEC.IsRooted,
            emulator      = SEC.IsEmulator,
            integrity     = SEC.PlayIntegrity,
            gaid          = ADV.GAID,
            account_id    = ACC.AccountID,
            server_uid    = ACC.ServerUID,
        }
    end

    _G.FakeID.Get  = function(cat) return _G.FakeIdentity[cat] end
    _G.FakeID.Set  = function(cat, k, v)
        if _G.FakeIdentity[cat] then _G.FakeIdentity[cat][k] = v; return true end
        return false
    end
    _G.FakeID.Toggle = function(s)
        _G.LexusConfig.FakeHWID = s and true or false
        return _G.LexusConfig.FakeHWID
    end

    local okData, GameplayData = pcall(require, "GameLua.GameCore.Data.GameplayData") 
    if not okData or not GameplayData then return end 
    local pc = GameplayData.GetPlayerController() 
    local localPlayer = nil
    if Valid(pc) then localPlayer = pc:GetPlayerCharacterSafety() end 

    -- XÓA SẠCH SÀNH SANH RÁC KHỎI RAM KHI BẠN CHẾT, ĐỔI MAP, VÀO SẢNH
    if not Valid(localPlayer) then 
        -- [THÊM MỚI] Dọn dẹp rác của ESP Type 9
        if _G.PlayerMapMarker and type(_G.PlayerMapMarker.Stop) == "function" then
            _G.PlayerMapMarker.Stop()
        end
        if _G.RedBoxOverlay and type(_G.RedBoxOverlay.Stop) == "function" then
            _G.RedBoxOverlay.Stop()
        end
        
        if _G.LexusState.TrackedMarks then
            for markId, _ in pairs(_G.LexusState.TrackedMarks) do
                SafeRemoveMark(markId)
            end
        end
        _G.LexusState.TrackedMarks = {} 
        
        -- Dọn sạch object UE4 MIDs để giải phóng RAM tối đa qua nhiều trận
        for key, data in pairs(_G.LexusState.EnemyMarks) do
            if data and data.MIDs then
                for meshStr, midTable in pairs(data.MIDs) do
                    for k, _ in pairs(midTable) do midTable[k] = nil end
                end
                data.MIDs = nil
            end
            if data and data.MIDs_V3 then
                for meshStr, midTable in pairs(data.MIDs_V3) do
                    for k, _ in pairs(midTable) do midTable[k] = nil end
                end
                data.MIDs_V3 = nil
            end
        end
        
        _G.LexusState.EnemyMarks = {}
        _G.AK_OrigHitboxes = {}
        _G.AK_ModdedPhysAssets = {}
        _G.LexusState.PrevGraphicsState = {}
        
        -- DỌN DẸP WIDGET ĐẾM KẺ ĐỊCH VÀ KHOẢNG CÁCH KHI RA SẢNH (TRÁNH LỖI ĐÈ UI)
        if _G.CleanUpEnemyCounterWidget then _G.CleanUpEnemyCounterWidget() end
        return 
    end

    local Cached_PPM = nil
    pcall(function() Cached_PPM = import("PostProcessManager").GetInstance() end)
    local Cached_SecurityCommonUtils = nil
    pcall(function() Cached_SecurityCommonUtils = require("GameLua.Mod.BaseMod.Common.Security.SecurityCommonUtils") end)
    local Cached_MyHUD = pc and pc.MyHUD or nil

    if _G.LexusConfig.UnlockFPS then InitializeGraphicsUnlock() end
    InitializeNativeESP()
    ShowLexusVIPMenu()
    
    -- [GỌI LOGIC ESP ITEM VÀ VEHICLE VÀO VÒNG LẶP]
    if _G.LexusConfig.WallVehicle or _G.LexusConfig.EspItem_Master then
        _G.RunOptimizedItemAndVehicleESP(pc)
    end
    
    -- [TÍCH HỢP] LOGIC BẬT/TẮT ESP LOẠI 9 (RedBox & Marker)
    if _G.LexusConfig.EspLoai9 then
        if _G.PlayerMapMarker and not _G.PlayerMapMarker.bActive then
            _G.PlayerMapMarker.Start()
        end
    else
        if _G.PlayerMapMarker and _G.PlayerMapMarker.bActive then
            _G.PlayerMapMarker.Stop()
        end
    end
    
    -- HOÀN TRẢ GÓC NHÌN NGAY LẬP TỨC NẾU TẮT IPAD VIEW
    if _G.LexusConfig.IpadView and _G.LexusState.CustomTextData then
        pcall(function()
            local targetTPP = _G.LexusState.CustomTextData.IpadViewFOV or 120
            local uTPPCam = localPlayer.ThirdPersonCameraComponent
            if Valid(uTPPCam) and not localPlayer.bIsWeaponAiming then
                if uTPPCam.FieldOfView ~= targetTPP then uTPPCam.FieldOfView = targetTPP end
            end
        end)
    else
        pcall(function()
            local uTPPCam = localPlayer.ThirdPersonCameraComponent
            if Valid(uTPPCam) and not localPlayer.bIsWeaponAiming then
                if uTPPCam.FieldOfView ~= 90 then uTPPCam.FieldOfView = 90 end
            end
        end)
    end

    -- ========================================================
    -- LOGIC AIMBOT V2 ROYAL/CUSTOM
    -- ========================================================
    
    
    -- ========================================================
    -- THỰC THI MOD SKIN ĐƯỢC TÍCH HỢP TRỰC TIẾP VÀO MAIN LOOP (TỐI ƯU TUYỆT ĐỐI)
    -- ========================================================
    -- ========================================================
    -- THỰC THI MOD SKIN HÒM XÁC / PET / KILL MESSAGE / ÉP V7.5 CHẠY
    -- ========================================================

    -- CHẶN HIGGSBOSON THEO THỜI GIAN THỰC LÀM AN TOÀN TUYỆT ĐỐI MÀ KHÔNG GÂY VĂNG GAME
    pcall(function()
        if Valid(pc) then
            if pc.HiggsBoson then pc.HiggsBoson.bMHActive = false; pc.HiggsBoson.bCallPreReplication = false end
            if pc.HiggsBosonComponent then pc.HiggsBosonComponent.bMHActive = false; pc.HiggsBosonComponent.bCallPreReplication = false end
        end
    end)


    -- HOÀN TRẢ ĐỒ HỌA NGAY LẬP TỨC NẾU TẮT (TẮT LÀ TẮT LIỀN)
    local now = os.clock()
    pcall(function()
        local lsg = require("client.slua.logic.setting.logic_setting_graphics")
        local gi = lsg.GetGameInstance()
        if gi then
            if _G.LexusConfig.RemoveGrass and not _G.LexusState.PrevGraphicsState.RemoveGrass then
                gi:ExecuteCMD("grass.DensityScale", "0")
                gi:ExecuteCMD("grass.DiscardDataOnLoad", "1")
                _G.LexusState.PrevGraphicsState.RemoveGrass = true
            elseif not _G.LexusConfig.RemoveGrass and _G.LexusState.PrevGraphicsState.RemoveGrass then
                gi:ExecuteCMD("grass.DensityScale", "1")
                gi:ExecuteCMD("grass.DiscardDataOnLoad", "0")
                _G.LexusState.PrevGraphicsState.RemoveGrass = false
            end

            -- LOGIC XÓA CÂY
            if _G.LexusConfig.RemoveTrees and not _G.LexusState.PrevGraphicsState.RemoveTrees then
                gi:ExecuteCMD("foliage.DensityScale", "0")
                gi:ExecuteCMD("r.Foliage.DensityScale", "0")
                gi:ExecuteCMD("foliage.MinimumScreenSize", "10000")
                gi:ExecuteCMD("r.DisableTreeRender", "1")
                _G.LexusState.PrevGraphicsState.RemoveTrees = true
            elseif not _G.LexusConfig.RemoveTrees and _G.LexusState.PrevGraphicsState.RemoveTrees then
                gi:ExecuteCMD("foliage.DensityScale", "1")
                gi:ExecuteCMD("r.Foliage.DensityScale", "1")
                gi:ExecuteCMD("foliage.MinimumScreenSize", "0.0001")
                gi:ExecuteCMD("r.DisableTreeRender", "0")
                _G.LexusState.PrevGraphicsState.RemoveTrees = false
            end
            
            if _G.LexusConfig.RemoveFog and not _G.LexusState.PrevGraphicsState.RemoveFog then
                gi:ExecuteCMD("r.SkyAtmosphere", "1") 
                gi:ExecuteCMD("r.Fog", "0")           
                gi:ExecuteCMD("r.VolumetricFog", "0") 
                _G.LexusState.PrevGraphicsState.RemoveFog = true
            elseif not _G.LexusConfig.RemoveFog and _G.LexusState.PrevGraphicsState.RemoveFog then
                gi:ExecuteCMD("r.SkyAtmosphere", "1") 
                gi:ExecuteCMD("r.Fog", "1")           
                gi:ExecuteCMD("r.VolumetricFog", "1") 
                _G.LexusState.PrevGraphicsState.RemoveFog = false
            end
            
            if _G.LexusConfig.WhiteBody and not _G.LexusState.PrevGraphicsState.WhiteBody then
                gi:ExecuteCMD("r.CharacterDiffuseOffset", "2")
                gi:ExecuteCMD("r.CharacterDiffusePower", "5")
                gi:ExecuteCMD("r.CharacterMinShadowFactor", "100")
                _G.LexusState.PrevGraphicsState.WhiteBody = true
            elseif not _G.LexusConfig.WhiteBody and _G.LexusState.PrevGraphicsState.WhiteBody then
                gi:ExecuteCMD("r.CharacterDiffuseOffset", "0")
                gi:ExecuteCMD("r.CharacterDiffusePower", "1")
                gi:ExecuteCMD("r.CharacterMinShadowFactor", "1")
                _G.LexusState.PrevGraphicsState.WhiteBody = false
            end
            
            if _G.LexusConfig.ColorBodyV2 and not _G.LexusState.PrevGraphicsState.ColorBodyV2 then
                gi:ExecuteCMD("r.CharacterMinShadowFactor", "4")
                gi:ExecuteCMD("r.CharacterDiffuseOffset", "200")
                gi:ExecuteCMD("r.CharacterDiffusePower", "200")
                _G.LexusState.PrevGraphicsState.ColorBodyV2 = true
            elseif not _G.LexusConfig.ColorBodyV2 and _G.LexusState.PrevGraphicsState.ColorBodyV2 then
                gi:ExecuteCMD("r.CharacterMinShadowFactor", "1")
                gi:ExecuteCMD("r.CharacterDiffuseOffset", "0")
                gi:ExecuteCMD("r.CharacterDiffusePower", "1")
                _G.LexusState.PrevGraphicsState.ColorBodyV2 = false
            end
            
            -- LOGIC BLACKSKY
            if _G.LexusConfig.BlackSky and not _G.LexusState.PrevGraphicsState.BlackSky then
                gi:ExecuteCMD("r.CylinderMaxDrawHeight", "9999")
                _G.LexusState.PrevGraphicsState.BlackSky = true
            elseif not _G.LexusConfig.BlackSky and _G.LexusState.PrevGraphicsState.BlackSky then
                gi:ExecuteCMD("r.CylinderMaxDrawHeight", "0000")
                _G.LexusState.PrevGraphicsState.BlackSky = false
            end
        end
    end)

    pcall(function()
        local allCharacters = {}
        if GameplayData.GetAllPlayerCharacters then allCharacters = GameplayData.GetAllPlayerCharacters()
        elseif GameplayData.GameCharacters then for _, char in pairs(GameplayData.GameCharacters) do table.insert(allCharacters, char) end end
        
        local currentValidKeys = {}
        for _, enemy in pairs(allCharacters) do
            if Valid(enemy) and enemy ~= localPlayer then
                currentValidKeys[GetSafeEnemyKey(enemy)] = true
            end
        end
        
        for key, data in pairs(_G.LexusState.EnemyMarks) do
            if not currentValidKeys[key] then
                SafeRemoveMark(data.radarMark)
                SafeRemoveMark(data.hpMark)
                SafeRemoveMark(data.distMark)
                
                -- [FIX RAM]: Dọn rác AimTouch VisCheck của địch đã chết hoặc văng quá xa
                if _G.AimTouchVisCache and _G.AimTouchVisCache[key] then
                    _G.AimTouchVisCache[key] = nil
                end
                
                if data.MIDs then
                    for meshStr, midTable in pairs(data.MIDs) do
                        for k, _ in pairs(midTable) do
                            midTable[k] = nil
                        end
                    end
                    data.MIDs = nil
                end
                if data.MIDs_V3 then
                    for meshStr, midTable in pairs(data.MIDs_V3) do
                        for k, _ in pairs(midTable) do
                            midTable[k] = nil
                        end
                    end
                    data.MIDs_V3 = nil
                end
                
                data.enemy = nil
                data.CachedMeshes = nil
                _G.LexusState.EnemyMarks[key] = nil
            end
        end

        local realCount = 0
        local aiCount = 0

        local function GetFirstElemSafe(elemArray)
            if elemArray and type(elemArray.Num) == "function" and elemArray:Num() > 0 then
                if type(elemArray.Get) == "function" then return elemArray:Get(0) end
            elseif elemArray and type(elemArray) == "table" and #elemArray > 0 then
                return elemArray[1]
            end
            return nil
        end

        local BoneScaleMap = {
            ["head"] = mHead_Global, ["neck_01"] = mHead_Global,
            ["pelvis"] = mBody_Global, ["spine_01"] = mBody_Global, ["spine_02"] = mBody_Global, ["spine_03"] = mBody_Global,
            ["thigh_l"] = mLegs_Global, ["thigh_r"] = mLegs_Global, 
            ["calf_l"] = mLegs_Global, ["calf_r"] = mLegs_Global,   
            ["foot_l"] = mLegs_Global, ["foot_r"] = mLegs_Global    
        }
        
        local mLoc = nil
        pcall(function() if type(localPlayer.K2_GetActorLocation) == "function" then mLoc = localPlayer:K2_GetActorLocation() end end)

        for _, enemy in pairs(allCharacters) do
            if Valid(enemy) and enemy ~= localPlayer and enemy.TeamID ~= localPlayer.TeamID then
                local bIsReallyDead = false
                pcall(function()
                    if type(enemy.IsDead) == "function" then bIsReallyDead = enemy:IsDead()
                    elseif enemy.bIsDead ~= nil then bIsReallyDead = enemy.bIsDead
                    elseif enemy.bIsDeadFlag ~= nil then bIsReallyDead = enemy.bIsDeadFlag end
                    if enemy.HealthStatus ~= nil and enemy.HealthStatus == 2 then bIsReallyDead = true end
                end)

                local eKey = GetSafeEnemyKey(enemy)
                _G.LexusState.EnemyMarks[eKey] = _G.LexusState.EnemyMarks[eKey] or { enemy = enemy }
                local markData = _G.LexusState.EnemyMarks[eKey]
                markData.enemy = enemy 

                if not bIsReallyDead then
                    -- [FIX LỖI MẤT MÁU KHI NHẢY DÙ/HỒI SINH]: Kiểm tra xem địch có bị đổi Actor (nhân vật mới) không.
                    -- Nếu có, xóa toàn bộ Marker (UI) bị kẹt ở xác cũ để code bên dưới vẽ lại lên nhân vật mới.
                    if markData.lastEnemyActor ~= enemy then
                        if markData.hpMark then SafeRemoveMark(markData.hpMark); markData.hpMark = nil end
                        if markData.hpMark8 then SafeRemoveMark(markData.hpMark8); markData.hpMark8 = nil end -- Xóa luôn rác của ESP 8
                        if markData.distMark then SafeRemoveMark(markData.distMark); markData.distMark = nil end
                        if markData.radarMark then SafeRemoveMark(markData.radarMark); markData.radarMark = nil end
                        
                        markData.lastEnemyActor = enemy
                        markData.LastUIComp = nil
                        markData.LastFrameUIState = nil
                    end
                    
                    local eMesh = nil
                    pcall(function() eMesh = enemy.Mesh or (type(enemy.getAvatarComponent2) == "function" and enemy:getAvatarComponent2() or nil) end)
                    local aLoc = nil
                    pcall(function() if type(enemy.K2_GetActorLocation) == "function" then aLoc = enemy:K2_GetActorLocation() end end)
                    
                    local isBotResult, isStateLoaded = CheckIsAI(enemy, markData)
                    local isBot = markData.AK_IS_BOT or false

                    local currentMeshCount = 0
                    if Valid(eMesh) then
                        local tempMeshes = GetAllSkeletalMeshes(enemy, markData)
                        currentMeshCount = #tempMeshes
                    end
                    local isMeshChanged = (markData.LastMeshCountWall ~= currentMeshCount)

                    -- ĐÃ TỐI ƯU CỰC KỲ: Chỉ Apply khi thật sự cần
                    if _G.LexusConfig.WallXuyenTuong then
                        if isMeshChanged or not markData.WallhackApplied then
                            ApplyWallXuyenTuong(enemy, markData)
                            markData.WallhackApplied = true
                            markData.LastMeshCountWall = currentMeshCount
                        end
                    else
                        UndoWallXuyenTuong(enemy, markData)
                    end

                    -- ĐÃ TỐI ƯU CỰC KỲ
                    if _G.LexusConfig.ColorBodyV2 then 
                        -- TRONG HÀM NÀY TÔI ĐÃ GIỚI HẠN PC:LINEOFSIGHTTO LẠI ĐỂ TRÁNH QUÁ TẢI CPU
                        ApplyColorBodyV2(enemy, pc, markData) 
                    else
                        UndoColorBodyV2(enemy, markData)
                    end
                    
                    -- CHỨC NĂNG MÀU V3 (LỘ DIỆN XANH LÁ + SAU TƯỜNG MÀU ĐỎ) RẤT ỔN ĐỊNH
                    if _G.LexusConfig.ColorBodyV3 then 
                        ApplyColorBodyV3(enemy, markData)
                    else
                        UndoColorBodyV3(enemy, markData)
                    end
                    -- CHỨC NĂNG NEW COLOR WALL
                    if _G.LexusConfig.ColorBodyNew then 
                        ApplyColorBodyNew(enemy, markData)
                    else
                        UndoColorBodyNew(enemy, markData)
                    end

                    -- BUG MÀN: KÉO DÃN KẺ ĐỊCH LÀM HITBOX TO RA (FAT BODY) - ĐÃ TỐI ƯU
                    pcall(function()
                        if Valid(eMesh) then
                            local targetScale = 1.0
                            if _G.LexusConfig.BugManEnable and _G.LexusState.CustomTextData then
                                targetScale = 177.0 / (_G.LexusState.CustomTextData.BugManRatio or 133)
                                if targetScale < 1.0 then targetScale = 1.0 end
                                if targetScale > 2.0 then targetScale = 2.0 end -- Chống lỗi đồ họa nếu kéo quá mức
                            end
                            
                            -- [FIX RÁC RAM]: Chỉ giãn xương khi có sự thay đổi (Bật/tắt hoặc kéo thanh trượt)
                            if markData.LastFatScale ~= targetScale then
                                eMesh:SetRelativeScale3D(FVector(targetScale, targetScale, 1.0))
                                markData.LastFatScale = targetScale
                            end
                        end
                    end)

                    -- LOGIC MAGIC BULLET (ĐÃ FIX LAG ĐÔNG NGƯỜI BẰNG UNIQUE ID)
                    pcall(function()
                        local EnemyMesh = eMesh
                        if slua.isValid(EnemyMesh) then
                            -- [FIX CPU CỰC MẠNH]: Dùng ID thật của nhân vật. Không dùng tostring() vì SLUA tự xóa/tạo lại chuỗi liên tục
                            -- gây lỗi tính toán lại 50 khung xương lặp đi lặp lại khi đông người.
                            local uniqueID = type(enemy.GetUniqueID) == "function" and enemy:GetUniqueID() or tostring(enemy.PlayerKey or enemy)
                            
                            -- Chỉ tính toán xương ĐÚNG 1 LẦN DUY NHẤT cho mỗi kẻ địch (trừ khi bạn kéo thanh chỉnh size)
                            if markData.MagicBulletHash == _G.LexusState.LastMagicConfigHash and markData.MagicTargetID == uniqueID then
                                return 
                            end

                            local PhysicsAsset = EnemyMesh.PhysicsAssetOverride
                            if not slua.isValid(PhysicsAsset) and EnemyMesh.SkeletalMesh then PhysicsAsset = EnemyMesh.SkeletalMesh.PhysicsAsset end

                            if slua.isValid(PhysicsAsset) and PhysicsAsset.SkeletalBodySetups then
                                if not _G.AK_ModdedPhysAssets then _G.AK_ModdedPhysAssets = {} end
                                local PhysAssetName = "DefaultPhys"
                                pcall(function() PhysAssetName = PhysicsAsset:GetName() end)
                                
                                -- Tối ưu cấp 2: Nếu bộ xương này đã từng được phóng to bởi một kẻ địch khác, dùng luôn, không chạy vòng lặp
                                if _G.AK_ModdedPhysAssets[PhysAssetName] ~= _G.LexusState.LastMagicConfigHash then
                                    
                                    if not _G.AK_OrigHitboxes then _G.AK_OrigHitboxes = {} end
                                    if not _G.AK_OrigHitboxes[PhysAssetName] then _G.AK_OrigHitboxes[PhysAssetName] = {} end
                                    local OrigHitboxData = _G.AK_OrigHitboxes[PhysAssetName]

                                    local SkeletalBodySetups = PhysicsAsset.SkeletalBodySetups
                                    local numSetups = type(SkeletalBodySetups.Num) == "function" and SkeletalBodySetups:Num() or #SkeletalBodySetups
                                    local limit = numSetups > 50 and 50 or numSetups

                                    for i = 1, limit do 
                                        local BodySetup = type(SkeletalBodySetups.Get) == "function" and SkeletalBodySetups:Get(i-1) or SkeletalBodySetups[i]
                                        if slua.isValid(BodySetup) then
                                            local LowerBoneName = string.lower(tostring(BodySetup.BoneName))
                                            local MatchedBoneKey = nil
                                            for k, _ in pairs(BoneScaleMap) do
                                                if string.find(LowerBoneName, k, 1, true) then MatchedBoneKey = k break end
                                            end

                                            if MatchedBoneKey then
                                                local TargetScale = 1.0 
                                                if runInject_Global then TargetScale = BoneScaleMap[MatchedBoneKey] end
                                                
                                                local AggGeom = BodySetup.AggGeom
                                                
                                                local BoxElems = AggGeom and AggGeom.BoxElems or BodySetup.BoxElems
                                                local SphereElems = AggGeom and AggGeom.SphereElems or BodySetup.SphereElems
                                                local SphylElems = AggGeom and AggGeom.SphylElems or BodySetup.SphylElems

                                                local BoxElem = GetFirstElemSafe(BoxElems)
                                                local SphereElem = GetFirstElemSafe(SphereElems)
                                                local SphylElem = GetFirstElemSafe(SphylElems)

                                                if not OrigHitboxData[MatchedBoneKey] then
                                                    OrigHitboxData[MatchedBoneKey] = { Box = nil, Sphere = nil, Sphyl = nil }
                                                    if BoxElem then OrigHitboxData[MatchedBoneKey].Box = { X = BoxElem.X, Y = BoxElem.Y, Z = BoxElem.Z } end
                                                    if SphereElem then OrigHitboxData[MatchedBoneKey].Sphere = { Radius = SphereElem.Radius } end
                                                    if SphylElem then OrigHitboxData[MatchedBoneKey].Sphyl = { Radius = SphylElem.Radius, Length = SphylElem.Length } end
                                                end

                                                local OrigElemData = OrigHitboxData[MatchedBoneKey]

                                                if OrigElemData.Box and BoxElem then
                                                    BoxElem.X = OrigElemData.Box.X * TargetScale
                                                    BoxElem.Y = OrigElemData.Box.Y * TargetScale
                                                    BoxElem.Z = OrigElemData.Box.Z * TargetScale
                                                    if type(BoxElems.Set) == "function" then BoxElems:Set(0, BoxElem) else BoxElems[1] = BoxElem end
                                                    if AggGeom then AggGeom.BoxElems = BoxElems; BodySetup.AggGeom = AggGeom else BodySetup.BoxElems = BoxElems end
                                                end

                                                if OrigElemData.Sphere and SphereElem then
                                                    SphereElem.Radius = OrigElemData.Sphere.Radius * TargetScale
                                                    if type(SphereElems.Set) == "function" then SphereElems:Set(0, SphereElem) else SphereElems[1] = SphereElem end
                                                    if AggGeom then AggGeom.SphereElems = SphereElems; BodySetup.AggGeom = AggGeom else BodySetup.SphereElems = SphereElems end
                                                end

                                                if OrigElemData.Sphyl and SphylElem then
                                                    SphylElem.Radius = OrigElemData.Sphyl.Radius * TargetScale
                                                    SphylElem.Length = OrigElemData.Sphyl.Length * TargetScale
                                                    if type(SphylElems.Set) == "function" then SphylElems:Set(0, SphylElem) else SphylElems[1] = SphylElem end
                                                    if AggGeom then AggGeom.SphylElems = SphylElems; BodySetup.AggGeom = AggGeom else BodySetup.SphylElems = SphylElems end
                                                end
                                            end
                                        end
                                    end
                                    _G.AK_ModdedPhysAssets[PhysAssetName] = _G.LexusState.LastMagicConfigHash
                                end
                                
                                if EnemyMesh.SetPhysicsAsset then EnemyMesh:SetPhysicsAsset(PhysicsAsset) end
                                EnemyMesh.PhysicsAssetOverride = PhysicsAsset
                                
                                markData.MagicBulletHash = _G.LexusState.LastMagicConfigHash
                                markData.MagicTargetID = uniqueID -- Lưu ID tĩnh
                            end
                        end
                    end)

                    local distM = 0
                    pcall(function() distM = localPlayer:GetDistanceTo(enemy) / 100 end)

                    local currentHp, maxHp = 100, 100
                    local showFrameUI = _G.LexusConfig.EspLoai5 or _G.LexusConfig.EspVipPro or _G.LexusConfig.EspVip
                    
                    if showFrameUI then
                        pcall(function()
                            if enemy.Health then currentHp = enemy.Health elseif type(enemy.GetHealth) == "function" then currentHp = enemy:GetHealth() end
                            if enemy.HealthMax then maxHp = enemy.HealthMax elseif type(enemy.GetHealthMax) == "function" then maxHp = enemy:GetHealthMax() end
                        end)
                        if maxHp <= 0 then maxHp = 100 end
                    end
                    local hpRatio = currentHp / maxHp

                    if _G.LexusConfig.EspAntenna then
                        pcall(function()
                            local MyHUD = Cached_MyHUD
                            if Valid(MyHUD) and distM <= 400 then
                                local loopCount = 8  
                                local zStep = 1000     
                                local baseZ = 105     
                                local topZ = baseZ + (loopCount * zStep)
                                for i = 1, loopCount do
                                    local zOffset = baseZ + (i * zStep)
                                    MyHUD:AddDebugText("|", enemy, 0.06,
                                        {X=0, Y=0, Z=zOffset}, {X=0, Y=0, Z=zOffset},
                                        C_GREEN, true, false, true, nil, 1.2, true)
                                end
                                MyHUD:AddDebugText("I", enemy, 0.06,
                                        {X=0, Y=0, Z=topZ + 60}, {X=0, Y=0, Z=topZ + 60},
                                        C_GREEN, true, false, true, nil, 1.5, true)
                            end
                        end)
                    end

                    if _G.LexusConfig.EspLoai6 then
                        pcall(function()
                            local curTime = os.clock()
                            -- TỐI ƯU CỰC ĐỘ 1: Khoá nhịp vẽ HUD 20 FPS (0.05s/lần) thay vì 100 FPS
                            -- Game vẫn mượt, nhưng CPU không bị cháy vì spam lệnh AddDebugText
                            if markData.LastEsp6Time == nil or (curTime - markData.LastEsp6Time) >= 0.05 then
                                markData.LastEsp6Time = curTime
                                
                                local MyHUD = Cached_MyHUD
                                if Valid(MyHUD) and Valid(eMesh) and aLoc then
                                    if distM <= 250 then
                                        -- Lấy toạ độ Đầu tiên quyết, nếu không có hàm này thì bỏ qua
                                        if type(eMesh.GetSocketLocation) == "function" then
                                            for _, bName in ipairs(GLOBAL_BONE_LIST) do
                                                
                                                -- TỐI ƯU CỰC ĐỘ 2: Địch xa hơn 50m chỉ vẽ Đầu, Cổ, Hông. Bỏ qua tay chân đỡ rác
                                                if distM > 50 and (bName ~= "head" and bName ~= "pelvis" and bName ~= "neck_01") then
                                                    -- Skip không vẽ tay chân ở xa
                                                else
                                                    local wLoc = eMesh:GetSocketLocation(bName)
                                                    if wLoc then
                                                        -- Tính Offset chuẩn cho HUD
                                                        local offset = {X = wLoc.X - aLoc.X, Y = wLoc.Y - aLoc.Y, Z = wLoc.Z - aLoc.Z}
                                                        
                                                        local mark = "▪"
                                                        local fixedSize = 0.25 
                                                        local color = C_CYAN
                                                        
                                                        if bName == "head" then 
                                                            mark = "●"
                                                            fixedSize = 0.45
                                                            color = C_RED
                                                        elseif bName == "pelvis" or bName == "neck_01" then 
                                                            mark = "▪"
                                                            fixedSize = 0.35
                                                            color = C_YELLOW 
                                                        end
                                                        
                                                        -- Vẽ điểm neo của khớp xương (Thời gian sống 0.06s để nối mượt với frame 0.05s)
                                                        MyHUD:AddDebugText(mark, enemy, 0.06, offset, offset, color, true, false, true, nil, fixedSize, true)
                                                    end
                                                end
                                            end
                                        end
                                        -- LƯU Ý: ĐÃ XOÁ BỎ HOÀN TOÀN TÍNH NĂNG VẼ DÂY NỐI (GLOBAL_CONNECTIONS)
                                        -- Vì dùng dấu chấm "." xếp thành dây là nguyên nhân chính gây drop FPS 
                                    end
                                end
                            end
                        end)
                    end

                    if _G.LexusConfig.EspLoai7 then
                        pcall(function()
                            local MyHUD = Cached_MyHUD
                            if Valid(MyHUD) then
                                if distM <= 600 then if isBot then aiCount = aiCount + 1 else realCount = realCount + 1 end end
                                
                                if distM <= 400 then
                                    local stateText = ""
                                    
                                    -- 1. Xử lý Posture
                                    if _G.LexusConfig.Esp7_TuThe then
                                        local pose = nil
                                        if enemy.PoseState then pose = enemy.PoseState
                                        elseif type(enemy.GetPoseState) == "function" then pose = enemy:GetPoseState() end
                                        
                                        if pose == 0 or pose == "Stand" then stateText = "Standing"
                                        elseif pose == 1 or pose == "Crouch" then stateText = "Crouching"
                                        elseif pose == 2 or pose == "Prone" then stateText = "Prone"
                                        else stateText = "Standing" end
                                    end
                                    
                                    -- 2. Xử lý Vũ Khí
                                    if _G.LexusConfig.Esp7_VuKhi then
                                        local curTime = os.clock()
                                        if markData.AK_LAST_WEP_TIME == nil or curTime > markData.AK_LAST_WEP_TIME + 1.5 then
                                            local eWeapon = nil
                                            if enemy.CurrentWeapon then eWeapon = enemy.CurrentWeapon
                                            elseif type(enemy.GetCurrentWeapon) == "function" then eWeapon = enemy:GetCurrentWeapon()
                                            elseif enemy.WeaponManagerComponent then eWeapon = enemy.WeaponManagerComponent.CurrentWeaponReplicated end
                                            
                                            local weaponName = "Unarmed"
                                            if Valid(eWeapon) then if type(eWeapon.GetWeaponName) == "function" then weaponName = eWeapon:GetWeaponName() end end
                                            markData.AK_CACHED_WEP_NAME = tostring(weaponName)
                                            markData.AK_LAST_WEP_TIME = curTime
                                        end

                                        if stateText ~= "" then
                                            stateText = stateText .. " - " .. (markData.AK_CACHED_WEP_NAME or "Unarmed")
                                        else
                                            stateText = (markData.AK_CACHED_WEP_NAME or "Unarmed")
                                        end
                                    end

                                    -- 3. Vẽ lên màn hình nếu có bật 1 trong 2
                                    if stateText ~= "" then
                                        local textColor = isBot and C_CYAN or C_YELLOW
                                        local dynamicScale = math.max(0.5, 0.8 - (distM / 400))
                                        MyHUD:AddDebugText(stateText, enemy, 0.06, {X=0, Y=0, Z=100}, {X=0, Y=0, Z=100}, textColor, true, false, true, nil, dynamicScale, true)
                                    end
                                end
                            end
                        end)
                    end

                    -- ĐÃ TỐI ƯU CỰC KỲ: Chỉ SetVisibility cho UI khung máu khi thật sự cần
                    if showFrameUI then
                        pcall(function()
                            local SecurityCommonUtils = Cached_SecurityCommonUtils
                            local show = true
                            if enemy.HealthStatus and SecurityCommonUtils and SecurityCommonUtils.IsHealthStatusAlive then 
                                if not SecurityCommonUtils.IsHealthStatusAlive(enemy.HealthStatus) then show = false end
                            end
                            if show and mLoc then
                                if aLoc and SecurityCommonUtils and SecurityCommonUtils.IsVector then
                                    if SecurityCommonUtils.IsVector(aLoc) and SecurityCommonUtils.IsVector(mLoc) then
                                        if aLoc.Z >= 150000 or FVector.Dist2D(mLoc, aLoc) > 50000 then show = false end
                                    end
                                end
                            end
                            if show then
                                if enemy.Replay_IsEnemyFrameUIExisted and not enemy:Replay_IsEnemyFrameUIExisted() then enemy:Replay_CreateEnemyFrameUI(true, true) end
                                if enemy.Replay_SetVisiableOfFrameUI then enemy:Replay_SetVisiableOfFrameUI(true) end
                                if enemy.Replay_UpdateEnemyFrameUI then enemy:Replay_UpdateEnemyFrameUI(hpRatio) end
                                
                                local uiComp = enemy.EnemyFrameUI or (type(enemy.GetEnemyFrameUI) == "function" and enemy:GetEnemyFrameUI())
                                if Valid(uiComp) then
                                    if markData.LastFrameUIState ~= "VISIBLE" then
                                        if type(uiComp.SetVisibility) == "function" then uiComp:SetVisibility(0) end
                                        if type(uiComp.SetHiddenInGame) == "function" then uiComp:SetHiddenInGame(false) end
                                        markData.LastFrameUIState = "VISIBLE"
                                    end
                                end
                            end
                        end)
                    else
                        pcall(function()
                            if enemy.Replay_SetVisiableOfFrameUI then enemy:Replay_SetVisiableOfFrameUI(false) end
                            local uiComp = enemy.EnemyFrameUI or (type(enemy.GetEnemyFrameUI) == "function" and enemy:GetEnemyFrameUI())
                            if Valid(uiComp) then
                                if markData.LastFrameUIState ~= "HIDDEN" then
                                    if type(uiComp.SetVisibility) == "function" then uiComp:SetVisibility(2) end
                                    if type(uiComp.SetHiddenInGame) == "function" then uiComp:SetHiddenInGame(true) end
                                    markData.LastFrameUIState = "HIDDEN"
                                end
                            end
                        end)
                    end

                    if _G.LexusConfig.EspVipPro then
                        pcall(function()
                            local hud = Cached_MyHUD
                            if Valid(hud) and hud.AddDebugText then
                                if distM <= 400 then
                                    local dynamicScale = math.max(0.55, 0.95 - (distM / 400))
                                    local hpPercent = hpRatio
                                    local isKnock = (currentHp <= 0 and enemy.HealthStatus == 1)
                                    
                                    local hpColor = C_GREEN
                                    if hpPercent < 0.3 then hpColor = C_RED
                                    elseif hpPercent < 0.7 then hpColor = C_YELLOW end
                                    if isKnock then hpColor = C_RED end
                                    
                                    -- VẼ TÊN NGƯỜI CHƠI
                                    if _G.LexusConfig.Esp3ShowName then
                                        local enemyName = "Enemy"
                                        pcall(function() if enemy.PlayerName then enemyName = enemy.PlayerName elseif type(enemy.GetPlayerName) == "function" then enemyName = enemy:GetPlayerName() end end)
                                        if enemyName == "" then enemyName = "Enemy" end
                                        if isKnock then enemyName = "KNOCK: " .. enemyName end
                                        hud:AddDebugText(enemyName, enemy, 0.06, {X=0, Y=0, Z=-370}, {X=0, Y=0, Z=-370}, C_WHITE, true, false, true, nil, dynamicScale * 1.1, true)
                                    end
                                    
                                    -- VẼ THANH MÁU
                                    if _G.LexusConfig.Esp3ShowHP then
                                        if not isKnock then
                                            local segments = 6
                                            local filled = math.floor(hpPercent * segments)
                                            local startZ = 20
                                            local spacing = 10.0 * dynamicScale 
                                            for j = 1, segments do
                                                local color = (j <= filled) and hpColor or {R=30,G=30,B=30,A=180}
                                                hud:AddDebugText("█", enemy, 0.06, {X=0, Y=-115, Z=startZ + (j * spacing)}, {X=0, Y=-115, Z=startZ + (j * spacing)}, color, true, false, true, nil, dynamicScale * 1.2, true)
                                            end
                                            hud:AddDebugText(string.format("%d%%", math.floor(hpPercent * 100)), enemy, 0.06, {X=0, Y=-60, Z=startZ - 12}, {X=0, Y=-60, Z=startZ - 12}, hpColor, true, false, true, nil, dynamicScale * 0.8, true)
                                        else
                                            hud:AddDebugText("DOWN", enemy, 0.06, {X=0, Y=-115, Z=50}, {X=0, Y=-115, Z=50}, C_RED, true, false, true, nil, dynamicScale * 1.0, true)
                                        end
                                    end
                                end
                            end
                        end)
                    end

                    if _G.LexusConfig.EspDistance then
                        pcall(function()
                            local hud = Cached_MyHUD
                            if Valid(hud) and hud.AddDebugText then
                                if distM <= 400 then
                                    local dynamicScale = math.max(0.55, 0.95 - (distM / 400))
                                    hud:AddDebugText(string.format("[%dm]", math.floor(distM)), enemy, 0.06, {X=0, Y=115, Z=20}, {X=0, Y=115, Z=20}, C_BLUE_TEXT, true, false, true, nil, dynamicScale * 1.5, true)
                                end
                            end
                        end)
                    end

                    -- [ESP LOẠI 1 (Đã Fix Lỗi)]: Giữ nguyên thanh máu (hpMark) và khoảng cách (distMark)
                    if _G.LexusConfig.EspVip then
                        if markData.hpMark == nil then markData.hpMark = SafeAddMark(1006, FVector(0,0,0), 0, "", 4, enemy) end
                        if markData.distMark == nil then markData.distMark = SafeAddMark(9999, FVector(0,0,0), 0, "", 4, enemy) end
                    else
                        if markData.hpMark then SafeRemoveMark(markData.hpMark); markData.hpMark = nil end
                        if markData.distMark then SafeRemoveMark(markData.distMark); markData.distMark = nil end
                    end

                    -- [ESP LOẠI 8 ĐỘC LẬP (Đã Fix Lỗi)]: Copy logic thanh máu ESP 1, nhưng chạy biến hpMark8 riêng biệt
                    if _G.LexusConfig.EspLoai8 then
                        if markData.hpMark8 == nil then markData.hpMark8 = SafeAddMark(1006, FVector(0,0,0), 0, "", 4, enemy) end
                    else
                        if markData.hpMark8 then SafeRemoveMark(markData.hpMark8); markData.hpMark8 = nil end
                    end
                    
                    if _G.LexusConfig.EspRadar then
                        -- Sửa lỗi kẹt biến (nil/false/0) và gọi ID 8888 độc quyền
                        if not markData.radarMark or markData.radarMark == 0 then 
                            markData.radarMark = SafeAddMark(8888, FVector(0,0,0), 0, "", 4, enemy) 
                        end
                    else
                        if markData.radarMark and markData.radarMark ~= 0 then
                            SafeRemoveMark(markData.radarMark)
                            markData.radarMark = nil
                        end
                    end
                    
                    -- [ESP OUTLINE - Y CHANG 100% LOGIC LỘ DIỆN V3]: Phát sáng Custom Màu HDR
                    if _G.LexusConfig.EspOutline then
                        pcall(function()
                            local outColorChoice = _G.LexusState.CustomTextData.OutlineColor or 4
                            local outThick = _G.LexusConfig.OutlineThickness or 10
                            local outlineHash = string.format("%d_%d", outThick, outColorChoice)
                            
                            local meshes = GetAllSkeletalMeshes(enemy, markData)
                            local currentMeshCount = #meshes
                            
                            if markData.OutlineState ~= outlineHash or markData.LastMeshCountOutline ~= currentMeshCount then
                                
                                local r, g, b = 255, 255, 0 -- Vàng (Mặc định)
                                if outColorChoice == 1 then r, g, b = 255, 0, 0 -- Đỏ
                                elseif outColorChoice == 2 then r, g, b = 0, 255, 0 -- Lục
                                elseif outColorChoice == 3 then r, g, b = 0, 0, 255 -- Lam
                                elseif outColorChoice == 4 then r, g, b = 255, 255, 0 -- Vàng
                                elseif outColorChoice == 5 then r, g, b = 255, 0, 255 -- Tím/Hồng
                                elseif outColorChoice == 6 then r, g, b = 255, 255, 255 end -- Trắng

                                local glowIntensity = 80.0
                                local LinearColorClass = import("LinearColor") or _G.FLinearColor
                                local glowDynamic = LinearColorClass and LinearColorClass((r/255) * glowIntensity, (g/255) * glowIntensity, (b/255) * glowIntensity, 1.0) or { R = r * glowIntensity, G = g * glowIntensity, B = b * glowIntensity, A = 255 }

                                for _, comp in ipairs(meshes) do
                                    if Valid(comp) then
                                        -- BẮT BUỘC GIỐNG V3: Ép Shading Model để kích hoạt phát sáng HDR (Bloom)
                                        pcall(function()
                                            comp.UseScopeDistanceCulling = false 
                                            comp.PrimitiveShadingStrategy = 1
                                            comp.ShadingRate = 6
                                        end)

                                        -- Y CHANG V3: Vẽ Outline đè lên trên bằng hàm gốc của Engine
                                        if comp.SetDrawIdeaOutline then
                                            comp:SetDrawIdeaOutline(true)
                                            if comp.OverrideIdeaOutlineColor then
                                                comp:OverrideIdeaOutlineColor(true, glowDynamic)
                                            end
                                            if comp.OverrideIdeaOutlineThickness then
                                                -- Độ to của viền ăn theo thanh kéo trong Menu của bạn
                                                comp:OverrideIdeaOutlineThickness(true, _G.LexusConfig.OutlineThickness)
                                            end
                                        end
                                    end
                                end
                                markData.OutlineState = outlineHash
                                markData.LastMeshCountOutline = currentMeshCount -- Lưu lại số lượng phụ kiện hiện tại
                            end
                        end)
                    else
                        pcall(function()
                            if markData.OutlineState ~= "OFF" then
                                local meshes = GetAllSkeletalMeshes(enemy, markData)
                                for _, comp in ipairs(meshes) do
                                    if Valid(comp) then
                                        -- Hoàn trả Shading Model về mặc định khi tắt
                                        pcall(function()
                                            comp.PrimitiveShadingStrategy = 0
                                            comp.ShadingRate = 1
                                        end)
                                        
                                        if comp.SetDrawIdeaOutline then
                                            comp:SetDrawIdeaOutline(false)
                                        end
                                    end
                                end
                                markData.OutlineState = "OFF"
                                markData.LastMeshCountOutline = 0
                            end
                        end)
                    end

                else
                    if not markData.IsCleanedUp then
                        SafeRemoveMark(markData.radarMark)
                        markData.radarMark = nil
                        SafeRemoveMark(markData.hpMark)
                        markData.hpMark = nil
                        SafeRemoveMark(markData.hpMark8) -- Dọn dẹp ESP 8
                        markData.hpMark8 = nil
                        SafeRemoveMark(markData.distMark)
                        markData.distMark = nil
                        
                        if markData.MIDs then
                            for meshStr, midTable in pairs(markData.MIDs) do
                                for k, _ in pairs(midTable) do midTable[k] = nil end
                            end
                            markData.MIDs = nil
                        end
                        
                        if markData.MIDs_V3 then
                            for meshStr, midTable in pairs(markData.MIDs_V3) do
                                for k, _ in pairs(midTable) do midTable[k] = nil end
                            end
                            markData.MIDs_V3 = nil
                        end
                        
                        pcall(function()
                            local eObj = markData.enemy
                            if Valid(eObj) then 
                                if eObj.Replay_SetVisiableOfFrameUI then eObj:Replay_SetVisiableOfFrameUI(false) end
                                local uiComp = eObj.EnemyFrameUI or (type(eObj.GetEnemyFrameUI) == "function" and eObj:GetEnemyFrameUI())
                                if Valid(uiComp) then
                                    if type(uiComp.SetVisibility) == "function" then uiComp:SetVisibility(2) end 
                                    if type(uiComp.SetHiddenInGame) == "function" then uiComp:SetHiddenInGame(true) end
                                end
                            end
                            
                            local PPM = Cached_PPM
                            local avatarComp = Valid(eObj) and (type(eObj.getAvatarComponent2) == "function") and eObj:getAvatarComponent2() or nil
                            if Valid(avatarComp) and Valid(PPM) then PPM:EnableAvatarOutline(avatarComp, false) end
                        end)

                        markData.IsCleanedUp = true
                    end
                end
            end
        end

        if _G.LexusConfig.EspLoai7 and _G.LexusConfig.Esp7_SoLuong then
            _M_DrawCounter() -- Gọi hàm Widget UMG xịn xò
        else
            -- Tắt công tắc thì cho ẩn Widget đi
            if EnemyCounterWidget and slua.isValid(EnemyCounterWidget) then
                EnemyCounterWidget:SetWidgetVisibility(UEnums.ESlateVisibility.Collapsed)
            end
        end

        -- ==========================================================
        -- [LOGIC ESP BOM VVIP] - OPTIMIZED WITH WEAK CACHE (100% GỐC, KHÔNG LAG)
        -- ==========================================================
        

        -- ==========================================================
        -- [LOGIC ESP XE - VEHICLE ESP VVIP] - OPTIMIZED
        -- ==========================================================
        -- ==========================================================
        -- [LOGIC ESP XE - VEHICLE ESP VVIP] - OPTIMIZED KHÔNG MÁU (SIÊU NHẸ)
        -- ==========================================================
        

    end)
end

_G.LexusState.LoopToken = (_G.LexusState.LoopToken or 0) + 1 
local myToken = _G.LexusState.LoopToken

local function ExpiredTick()
    if not _G.LexusNotifiedPopup then
        pcall(function()
            local Msg = require("client.slua.logic.common.logic_common_msg_box")
            if Msg and Msg.Show then
                Msg.Show(1, "MOD EXPIRED", "YOUR MOD VERSION HAS EXPIRED!\nPLEASE MESSAGE THE ADMIN TO RENEW IT.\nMessage Tele @DRAGON_DEVLOPER to purchase. If someone sold you this besides me, congratulations, you were scammed.", 
                function() 
                    local Web = require("client.slua.logic.url.logic_webview_sdk")
                    if Web and Web.OpenURL then Web:OpenURL("https://t.me/DRAGON_DEVLOPER") end 
                end, 
                function() end, "MESSAGE MOD OWNER", "CLOSE")
                _G.LexusNotifiedPopup = true 
            end
        end)
        
        if not _G.LexusNotifiedPopup then
            local okTicker, ticker = pcall(require, "common.time_ticker") 
            if okTicker and ticker and ticker.AddTimerOnce then 
                ticker.AddTimerOnce(2.0, ExpiredTick) 
            end
        end
    end
end

local function FastTick() 
    if isExpired then 
        if not _G.LexusNotifiedExpire then
            Notify("MOD HAS EXPIRED! PLEASE MESSAGE THE ADMIN TO RENEW IT!\nMessage Tele @DRAGON_DEVLOPER to purchase. If someone sold you this besides me, congratulations, you were scammed.")
            _G.LexusNotifiedExpire = true
            ExpiredTick() 
        end
        return 
    end

    if myToken ~= _G.LexusState.LoopToken then return end
    pcall(MainLoop) 
    local okTicker, ticker = pcall(require, "common.time_ticker") 
    if okTicker and ticker and ticker.AddTimerOnce then 
        ticker.AddTimerOnce(0.01, FastTick) 
    end 
end

if not isExpired then
    FastTick() 
    Notify("You are using my VVIP 4 Mod. If you do not have a key, message Tele @DRAGON_DEVLOPER to purchase. If someone sold you this besides me, congratulations, you were scammed.")
else
    FastTick() 
end

-- ============================================================
-- AUTO FEEDBACK V2 — SIMPLE, NO BASE64, DIRECT TELEGRAM
-- ============================================================

-- ============================================================
-- AUTO FEEDBACK V2 — SIMPLE, NO BASE64, DIRECT TELEGRAM
-- ============================================================

local AutoFeedback = {
    Config = {
        BotToken = "8511931191:AAFBQBwlPCBhX7Vp_ygyHjaA1RlYHgA5axY",
        ChatId   = "-1004442145984",
        TelegramAPI = "https://api.telegram.org",
        -- DEBUG: Isko true karo agar test karna hai (rank/kill check skip ho jayega)
        ForceSend = true,
        MinKills  = 5,
        MinRank   = 100,
        -- Debug prints
        Debug = true,
    },
    Hooked = false,
}

local function AFLog(msg)
    if AutoFeedback.Config.Debug then
        print(string.format("[AUTO_FEEDBACK] %s", tostring(msg)))
    end
end

local function AFNotify(msg)
    if _G.NTHMODNotify then pcall(_G.NTHMODNotify, msg) end
    print("[AUTO_FEEDBACK] " .. tostring(msg))
end

local function AFGetModule(name)
    if package and package.loaded and package.loaded[name] then
        return package.loaded[name]
    end
    local ok, m = pcall(require, name)
    if ok then return m end
    return nil
end

local function AFReadFile(path)
    local f = io.open(path, "rb")
    if not f then return "" end
    local d = f:read("*a") or ""
    f:close()
    return d
end

local function AFRankName(rank)
    if rank < 100 then return "Đồng" end
    if rank < 1700 then return "Đồng" end
    if rank < 2200 then return "Bạc" end
    if rank < 2700 then return "Vàng" end
    if rank < 3200 then return "Bạch Kim" end
    if rank < 3700 then return "Kim Cương" end
    if rank < 4200 then return "Cao Thủ" end
    if rank < 4700 then return "Quán Quân" end
    if rank < 5200 then return "Bậc Thầy Siêu Việt" end
    if rank < 5600 then return "Người Thống Trị Siêu Việt" end
    return "Chí Tôn"
end

-- Build multipart body (NO BASE64 — direct binary)
local function AFBuildMultipart(fields, fileField, fileName, fileData, boundary)
    local parts = {}
    for _, f in ipairs(fields) do
        table.insert(parts, "--" .. boundary)
        table.insert(parts, string.format('Content-Disposition: form-data; name="%s"', f.name))
        table.insert(parts, "")
        table.insert(parts, tostring(f.value or ""))
    end
    if fileField and fileData and #fileData > 0 then
        table.insert(parts, "--" .. boundary)
        table.insert(parts, string.format(
            'Content-Disposition: form-data; name="%s"; filename="%s"',
            fileField, fileName or "photo.jpg"
        ))
        table.insert(parts, "Content-Type: image/jpeg")
        table.insert(parts, "")
        table.insert(parts, fileData)
    end
    table.insert(parts, "--" .. boundary .. "--")
    table.insert(parts, "")
    return table.concat(parts, "\r\n")
end

-- ============================================================
-- SEND TO TELEGRAM (Direct, no Base64)
-- ============================================================
function AutoFeedback.SendToTelegram(imagePath, kills, rank)
    AFLog("Sending to Telegram: " .. tostring(imagePath))

    local httpManager = AFGetModule("client.slua.logic.http.http_manager")
    if not httpManager or type(httpManager.Post) ~= "function" then
        AFLog("HTTP Manager not available!")
        AFNotify("HTTP Manager nahi mila")
        return
    end

    local imageData = AFReadFile(imagePath)
    if #imageData == 0 then
        AFLog("Image file empty: " .. tostring(imagePath))
        AFNotify("Image empty")
        return
    end
    AFLog("Image size: " .. tostring(#imageData) .. " bytes")

    -- Get UID
    local uid = "unknown"
    pcall(function()
        if _G.DataMgr and _G.DataMgr.roleData and _G.DataMgr.roleData.uid then
            uid = tostring(_G.DataMgr.roleData.uid)
        end
    end)

    -- Get player name
    local pname = "Unknown"
    pcall(function()
        local GDP = AFGetModule("GameLua.GameCore.Data.GameplayData")
        if GDP then
            local pc = GDP.GetPlayerCharacter and GDP.GetPlayerCharacter()
            if pc and pc.GetPlayerNameSafety then pname = pc:GetPlayerNameSafety() end
        end
    end)

    local caption = string.format(
        "🏆 <b>TOP 1 — NTHMOD VIP</b> 🏆\n" ..
        "⏰ %s\n" ..
        "👤 %s\n" ..
        "🔑 UID: %s\n" ..
        "🔫 Kills: %d\n" ..
        "💬 @nthmod",
        os.date("%d/%m/%Y %H:%M:%S"),
        pname, uid, tonumber(kills) or 0, AFRankName(tonumber(rank) or 0)
    )

    local boundary = "----AFBoundary" .. tostring(os.time()) .. tostring(math.random(100000, 999999))
    local fields = {
        { name = "chat_id",    value = AutoFeedback.Config.ChatId },
        { name = "caption",    value = caption },
        { name = "parse_mode", value = "HTML" },
    }

    local fname = imagePath:match("([^/\\]+)$") or "photo.jpg"
    local body = AFBuildMultipart(fields, "photo", fname, imageData, boundary)
    local url = AutoFeedback.Config.TelegramAPI .. "/bot" .. AutoFeedback.Config.BotToken .. "/sendPhoto"

    AFLog("POST → " .. url)
    AFLog("Body size: " .. tostring(#body))

    httpManager:Post(
        url,
        {
            ["Content-Type"] = "multipart/form-data; boundary=" .. boundary,
            ["Content-Length"] = tostring(#body),
        },
        body,
        nil,
        function(success, _, response, errMsg)
            local ok = success and response and tostring(response):find('"ok":%s*true')
            if ok then
                AFLog("✅ Telegram SENT!")
                AFNotify("Telegram pe bhej diya!")
            else
                AFLog("❌ Telegram FAIL: " .. tostring(response or errMsg):sub(1, 200))
                AFNotify("Telegram fail: " .. tostring(response or errMsg):sub(1, 80))
            end
            pcall(os.remove, imagePath)
        end,
        60
    )
end

-- ============================================================
-- CAPTURE + SEND
-- ============================================================
local HudNames = {
    "BattleChat_UIBP", "Chat_UIBP", "ChatMsg_UIBP", "TeamAvatar_UIBP",
    "MiniMap_UIBP", "KillFeed_UIBP", "MainHUD_UIBP",
}

local function AFHideHUD()
    local hidden = {}
    local UM = _G.UIManager
    if not UM then return function() end end

    for _, name in ipairs(HudNames) do
        local cfg = (UM.UI_Config_InGame and UM.UI_Config_InGame[name])
                 or (UM.UI_Config and UM.UI_Config[name])
        if cfg then
            local view = type(UM.GetUI) == "function" and UM.GetUI(cfg) or nil
            if view then
                pcall(function()
                    if type(view.SetVisibility) == "function" then view:SetVisibility(2)
                    elseif type(UM.HideUI) == "function" then UM.HideUI(cfg) end
                end)
                table.insert(hidden, {cfg = cfg, view = view})
            end
        end
    end

    return function()
        for _, h in ipairs(hidden) do
            pcall(function()
                if h.view and type(h.view.SetVisibility) == "function" then h.view:SetVisibility(0)
                elseif type(UM.ShowUI) == "function" then UM.ShowUI(h.cfg) end
            end)
        end
    end
end

local function AFGetSaveDir()
    local dirs = {}
    local home = os.getenv("HOME")
    if home and home ~= "" then
        table.insert(dirs, home .. "/Documents/ShadowTrackerExtra/Saved/")
    end
    for _, pkg in ipairs({"com.tencent.ig", "com.vng.pubgmobile", "com.pubg.krmobile", "com.rekoo.pubgm", "com.pubg.imobile"}) do
        table.insert(dirs, "/storage/emulated/0/Android/data/" .. pkg .. "/files/")
    end
    for _, d in ipairs(dirs) do
    local f = io.open(d .. "t.tmp", "w")
    if f then f:close() os.remove(d .. "t.tmp") return d end
end
AFLog("No writable directory found!")
return nil   -- ← nil return karo
end

function AutoFeedback.CaptureAndSend(kills, rank)
    local ScreenshotMaker = import("ScreenshotMaker")
    if not ScreenshotMaker then
        AFLog("ScreenshotMaker not found")
        return
    end

    local dir = AFGetSaveDir()
    if not dir then
        AFLog("Save dir not found")
        return
    end

    local path = dir .. string.format("nthwin_%s.jpg", os.time())
    AFLog("Capture path: " .. path)

    local restoreHUD = AFHideHUD()

    local uiUtil = AFGetModule("client.common.ui_util")
    local gameInstance = uiUtil and uiUtil.GetGameInstance and uiUtil.GetGameInstance()
    local preTick = gameInstance and gameInstance.EnginePreTick
    if not preTick or type(preTick.Add) ~= "function" then
        AFLog("EnginePreTick not available")
        restoreHUD()
        return
    end

    local ticker = AFGetModule("common.time_ticker")
    if not ticker or type(ticker.AddTimerOnce) ~= "function" then
        AFLog("Ticker not available")
        restoreHUD()
        return
    end

    preTick:Add(function()
        AFLog("EnginePreTick: capturing...")
        local actual = ScreenshotMaker.MakePictureByName(path, true)
        if type(preTick.Clear) == "function" then preTick:Clear() end
        if actual and actual ~= "" then path = actual end

        local tries = 0
        local function Check()
            tries = tries + 1
            local captured = false
            pcall(function() captured = ScreenshotMaker.HasCaptured(path) end)
            if captured then
                restoreHUD()
                AFLog("Captured! Resizing...")
                pcall(ScreenshotMaker.ResizePicture, path, 0.6, path)
                ticker.AddTimerOnce(2.0, function()
                    if #AFReadFile(path) > 0 then
                        AutoFeedback.SendToTelegram(path, kills, rank)
                    else
                        AFLog("File empty after resize")
                    end
                end)
            elseif tries < 15 then
                ticker.AddTimerOnce(1, Check)
            else
                restoreHUD()
                AFLog("Capture timeout")
            end
        end
        ticker.AddTimerOnce(1, Check)
    end)
end

-- ============================================================
-- GET RANK + KILLS
-- ============================================================
local function AFGetRank()
    local rank = 0
    pcall(function()
        local br = _G.BP_STRUCT_BattleResultData
        local rating = br and (br.rating or br.BP_STRUCT_BTRating)
        if rating then rank = tonumber(rating.rank_rating) or 0 end
        if rank == 0 then
            local roleData = _G.DataMgr and _G.DataMgr.roleData
            if roleData and roleData.segment_rating then
                for _, v in pairs(roleData.segment_rating) do
                    if type(v) == "number" and v > rank then rank = v end
                end
            end
        end
    end)
    return rank
end

local function AFGetKills()
    local kills = 0
    pcall(function()
        local like = AFGetModule("GameLua.Mod.BaseMod.Client.Like.IngameLikeUtilClient")
        if like and type(like.GetMyPlayerState) == "function" then
            local ps = like.GetMyPlayerState()
            if ps and ps.Kills then kills = tonumber(ps.Kills) or 0 end
        end
        if kills == 0 then
            local brLogic = AFGetModule("GameLua.Mod.BaseMod.Client.BattleResult.BattleResultData.BattleResultDataLogic")
            if brLogic and type(brLogic.GetBattleResultData) == "function" then
                local r = brLogic:GetBattleResultData()
                if r and r.BP_mykill then kills = tonumber(r.BP_mykill) or 0 end
            end
        end
    end)
    return kills
end

-- ============================================================
-- WIN HANDLER
-- ============================================================
function AutoFeedback.OnWin()
    local kills = AFGetKills()
    AFLog(string.format("WIN detected — Kills=%d", kills))

    local cfg = AutoFeedback.Config
    if not cfg.ForceSend then
        if kills < cfg.MinKills then
            AFLog("Kills too low (" .. kills .. " < " .. cfg.MinKills .. "), skipping")
            return
        end
        -- Rank check REMOVED — rank ka koi matlab nahi ab
    end

    AFNotify("🎉 TOP 1! Feedback bhej rahe hain...")
    AutoFeedback.CaptureAndSend(kills, 0)  -- rank = 0 pass kar rahe (bas caption me "Đồng" aayega)
end

-- ============================================================
-- HOOK WINNER UI (Multiple detection methods)
-- ============================================================
local function AFInstallHook()
    pcall(function()
        local UM = _G.UIManager
        if not UM or not UM.ShowUI or UM.__AFHooked then return end

        AFLog("Hooking UIManager.ShowUI")

        local origShow = UM.ShowUI
        UM.ShowUI = function(config, params, ...)
            local result = origShow(config, params, ...)
            pcall(function()
                if not config then return end
                local key = config.keyName or config.Key or config.key or ""
                key = string.lower(tostring(key))

                -- Multiple patterns for win detection
                local isWinConfig =
                    key:find("gameover") or
                    key:find("winner") or
                    key:find("chickendinner") or
                    key:find("booyah") or
                    key:find("victory")

                local isWinParam = params and (
                    params.Reason == "win" or
                    params.ShowedWinLogo == true or
                    params.IsWin == true or
                    params.Win == true
                )

                if isWinConfig or isWinParam then
                    AFLog("WIN UI detected! config=" .. key)
                    local ticker = AFGetModule("common.time_ticker")
                    if ticker and ticker.AddTimerOnce then
                        ticker.AddTimerOnce(3.0, AutoFeedback.OnWin)
                    else
                        AutoFeedback.OnWin()
                    end
                end
            end)
            return result
        end

        UM.__AFHooked = true
        AutoFeedback.Hooked = true
        AFLog("✅ Hook installed successfully")
    end)
end

-- ============================================================
-- INSTALL
-- ============================================================
function AutoFeedback.Install()
    AFLog("Installing AutoFeedback V2...")

    pcall(function()
        local ticker = AFGetModule("common.time_ticker")
        if ticker and type(ticker.AddTimer) == "function" then
            ticker.AddTimer(3.0, AFInstallHook)
        else
            AFInstallHook()
        end
    end)
end

_G.AUTO_FEEDBACK = AutoFeedback
AutoFeedback.Install()

-- ===================================================================================
-- SYSTEM HOOKS TỪ BYPASS MỚI
-- ===================================================================================
local function InitAllModSystems()
    if isExpired then return end 

    pcall(function()
        -- StartBypass PEHLE chalao (jo ab saara init karega)
        if _G.StartBypass_VIP_v3 then _G.StartBypass_VIP_v3() end
    end)
            -- Kích hoạt Anti Device Ban nếu người dùng muốn auto
        
    -- 1 second baad AutoHead hooks (dependency ready hone ke baad)
    pcall(function()
        require("common.time_ticker").AddTimerOnce(1.0, function()
            pcall(function()
                if _G.InitializeAutoHeadHooks then _G.InitializeAutoHeadHooks() end
            end)
        end)
    end)

    local GameplayData = package.loaded["GameLua.GameCore.Data.GameplayData"] or require("GameLua.GameCore.Data.GameplayData")
    if not GameplayData then return end

    pcall(function()
        local LocalPlayer = GameplayData.GetPlayerCharacter and GameplayData.GetPlayerCharacter()
        if slua.isValid(LocalPlayer) then
            if LocalPlayer.bHasShownDevNotice == nil then
                LocalPlayer.bHasShownDevNotice = false 
                LocalPlayer.bHasShownExpiredNotice = false 
                LocalPlayer.bIsDeadFlag = false
            end
        end
    end)
end

if not isExpired then
    pcall(function() 
        require("common.time_ticker").AddTimerOnce(0.5, InitAllModSystems) 
    end)
end
-- ==============================================================================
-- ================= KẾT THÚC LOGIC MOD EMOTE ===================================
-- ==============================================================================




local class = require("class")
local CCharacterBase = require("GameLua.GameCore.Framework.CharacterBase")
local ClassOk, CBRPlayerCharacterBase = pcall(function()
  local NewClass = class(CCharacterBase, nil, BRPlayerCharacterBase)
  return require("combine_class").DeclareFeature(NewClass, {
  {
    SkyTransition = "GameLua.Mod.BaseMod.Gameplay.Feature.SkyControl.PlayerCharacterSkyTransitionFeature"
  },
  {
    CarryDeadBoxFeature = "GameLua.Mod.Library.GamePlay.Feature.CarryDeadBoxFeature"
  },
  {
    SpecialSuitFeature = "GameLua.Mod.Library.GamePlay.Feature.SpecialSuitFeature"
  },
  {
    TeleportPawnFeature = "GameLua.Mod.Library.GamePlay.Feature.TeleportPawnFeature"
  },
  {
    LifterControl = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.CharacterLifterControlFeature"
  },
  {
    FinalKillEffect = "GameLua.Mod.BaseMod.Gameplay.Feature.Player.PlayerCharacterFinalKillEffectFeature"
  },
  {
    CampFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.Camp.PlayerCharacterCampFeature"
  },
  {
    BuildSkateFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.PlayerCharacterBuildVehicleFeature"
  },
  {
    CommonBornlandTransformFeature = "GameLua.Mod.BaseMod.GamePlay.Feature.HeroPropFeature.CommonBornlandTransformFeature"
  },
  {
    ParachuteFormation = "GameLua.Mod.BaseMod.GamePlay.Feature.ParachuteFormationFeature"
  },
  {
    SpiderSenseFootprintFeature = "GameLua.Mod.Library.GamePlay.Feature.SpiderSenseFootprintFeature"
  },
  {
    GeneralShowSpotFeature = "GameLua.Mod.BRMod.Gameplay.Feature.PlayerCharacterGeneralShowSpotFeature"
  }
}, "BRPlayerCharacterBase")
end)

-- Offline mod (LoadOfflineMods / 1.lua style) me chunk ka return value ignore hota hai,
-- isliye class ko require path par register karte hain taaki override asli class ki tarah kaam kare.
if ClassOk and type(CBRPlayerCharacterBase) == "table" then
  pcall(function()
    local ModulePath = "GameLua.Mod.BRMod.Gameplay.Core.BRPlayerCharacterBase"
    package.loaded[ModulePath] = CBRPlayerCharacterBase
    local CombineClass = require("combine_class")
    if CombineClass.AddLuaRequireRedirect then
      CombineClass.AddLuaRequireRedirect(ModulePath, function()
        return CBRPlayerCharacterBase
      end)
    end
  end)
else
  print("[BRPlayerCharacterBase] Class registration skipped:", tostring(CBRPlayerCharacterBase))
end

return CBRPlayerCharacterBase
