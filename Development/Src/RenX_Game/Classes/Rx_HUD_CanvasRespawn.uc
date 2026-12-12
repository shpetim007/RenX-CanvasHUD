/** The five free entries used by the SDK's last-character selector. */
class Rx_HUD_CanvasRespawn extends Rx_HUD_CanvasView;

var array<class<Rx_FamilyInfo> > Choices;
var array<int> Indices;
var int Selection, Team;
var string LeftKey, RightKey;
var bool bWasOpen;
var Rx_PRI OwnerPRI;

function bool Available()
{
	return PC!=None && PC.PlayerReplicationInfo!=None && !PC.PlayerReplicationInfo.bOnlySpectator &&
		!PC.PlayerReplicationInfo.bOutOfLives && PC.GetTeamNum()<2 && PC.WorldInfo.GRI!=None &&
		!PC.WorldInfo.GRI.bMatchIsOver && (PC.IsInState('PlayerWaiting') || PC.IsInState('Dead'));
}

function Refresh()
{
	local Rx_MapInfo Map;
	local array<class<Rx_FamilyInfo> > Standard, Roster;
	local int I, Wanted;
	local Rx_PlayerInput InputDevice;
	local Rx_PRI PRI;

	PRI = Rx_PRI(PC.PlayerReplicationInfo);
	if(PRI==None)
		return;
	if(PRI==OwnerPRI && Team==PC.GetTeamNum() && Indices.Length>0)
		Wanted = Indices[Selection];
	else
		Wanted = PRI.LastFreeCharacterClass;
	OwnerPRI = PRI;
	Team = PC.GetTeamNum();
	Choices.Length = 0;
	Indices.Length = 0;
	Selection = 0;
	Map = Rx_MapInfo(PC.WorldInfo.GetMapInfo());
	if(Team==TEAM_GDI)
	{
		Standard = class'Rx_PurchaseSystem'.default.GDIInfantryClasses;
		if(Map!=None)
			Roster = Map.GDIInfantryArray;
	}
	else
	{
		Standard = class'Rx_PurchaseSystem'.default.NodInfantryClasses;
		if(Map!=None)
			Roster = Map.NodInfantryArray;
	}
	if(Roster.Length==0)
		Roster = Standard;
	// The controller asks for the class by index. Keep the actual map slot,
	// including gaps, and respect the server's free class check.
	for(I=0; I<Min(5,Min(Standard.Length,Roster.Length)); ++I)
	{
		if(Standard[I]==None || Roster[I]==None || Standard[I].default.BasePurchaseCost!=0 ||
			Roster[I].default.BasePurchaseCost!=0)
			continue;
		if(I==Wanted)
			Selection = Indices.Length;
		Indices.AddItem(I);
		Choices.AddItem(Roster[I]);
	}
	InputDevice = Rx_PlayerInput(PC.PlayerInput);
	if(InputDevice!=None)
	{
		LeftKey = Caps(InputDevice.GetUDKBindNameFromCommand("GBA_StrafeLeft"));
		RightKey = Caps(InputDevice.GetUDKBindNameFromCommand("GBA_StrafeRight"));
	}
	if(LeftKey=="")
		LeftKey = "LEFT";
	if(RightKey=="")
		RightKey = "RIGHT";
}

function bool HandleKey(name Key)
{
	local int Step;
	if(!Available() || !bWasOpen || Choices.Length<2 || OwnerPRI!=PC.PlayerReplicationInfo || Team!=PC.GetTeamNum())
		return false;
	if(Key=='Left' || string(Key)~=LeftKey)
		Step = -1;
	else if(Key=='Right' || string(Key)~=RightKey)
		Step = 1;
	else
		return false;

	Selection = (Selection+Step+Choices.Length)%Choices.Length;
	OwnerPRI.SetLastFreeCharacter(Indices[Selection]);
	PC.ClientPlaySound(SoundCue'RenXPurchaseMenu.Sounds.RenXPTSoundTest2_Cue');
	return true;
}

function Render()
{
	local string ActionText;
	local bool bDead;
	local int Countdown;
	local float X, Y;
	local class<Rx_FamilyInfo> Family;

	if(!Available())
	{
		bWasOpen = false;
		return;
	}
	if(!bWasOpen || OwnerPRI!=PC.PlayerReplicationInfo || Team!=PC.GetTeamNum())
		Refresh();
	bWasOpen = true;
	BeginView();
	bDead = PC.IsInState('Dead');
	if(bDead)
	{
		Picture(Texture2D'RenXHud.T_DeathIcon_GenericSkull',571,487,224,204,true);
		Label("You have died.",543,532,280,23,Bright,1);
		if(PC.bFrozen && PC.IsTimerActive())
			Countdown = Max(1,FCeil(PC.MinRespawnDelay-PC.GetTimerCount()));
	}
	if(Choices.Length==0)
		return;
	Family = Choices[Selection];
	X = 1114;
	Y = 500;
	Picture(Texture2D'RenXHud.T_RespawnUI_Hexagon_Big',X-26,Y-24,184,164,true);
	Picture(Family.default.PT_Icon,X+13,Y+15,106,63,true);
	Label(Family.default.UIString,X+17,Y+61,98,22,Bright,1,0.9);
	if(Choices.Length>1)
	{
		Label(LeftKey$"  <",X-74,Y+43,68,24,Ink,2);
		Label(">  "$RightKey,X+138,Y+43,68,24,Ink);
	}
	if(Countdown>0)
		ActionText = "IN "$Countdown$"s";
	else if(!PC.WorldInfo.GRI.bMatchHasBegun)
		ActionText = PC.bPlayerIsReady ? "READY" : "WAITING";
	else
		ActionText = "SPAWN";
	Picture(Texture2D'RenXHud.T_RespawnUI_Hexagon_Spawn',X+8,Y+96,116,54);
	Label(ActionText,X+37,Y+114,58,17,Bright,1);
}

defaultproperties
{
	Team=-1
}
