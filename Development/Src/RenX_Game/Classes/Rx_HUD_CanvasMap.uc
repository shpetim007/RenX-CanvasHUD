/**
 * Shared Canvas renderer for the rotating minimap and north-up overview map.
 * Uses the map-authored UT/RenX MapInfo material and coordinate calibration.
 */
class Rx_HUD_CanvasMap extends Rx_Hud_Component;

var Rx_MapInfo MapInfo;
var Texture2D InfantryFriendlyIcon;
var Texture2D InfantryEnemyIcon;
var Texture2D InfantryNeutralIcon;
var Texture2D VehicleFriendlyIcon;
var Texture2D VehicleEnemyIcon;
var Texture2D VehicleNeutralIcon;
var Texture2D PlayerVehicleIcon;

// One small atlas per HUD, shared by the minimap and overview. Store only
// the neutral art, never any actor, team, position or visibility state.
const RadarCell = 64;
const RadarColumns = 8;
var transient ScriptedTexture RadarAtlas;
var transient array<Texture> RadarArt;
var int ReadyArtCount;
var bool bAtlasUnavailable;

var float MinimapWorldRange;
var float MinimapX;
var float MinimapY;
var float MinimapSize;
var float OverviewX;
var float OverviewY;
var float OverviewSize;
var bool bMapFontRenderInfoReady;
var FontRenderInfo MapFontRenderInfo;
var Texture2D WhiteTexture;
var array<CanvasUVTri> InfantryHexTriangles, NeedleTriangles;
var array<Pawn> CachedRadarPawns;
var array<Actor> CachedRadarActors;
var WorldInfo CachedRadarWorld;
var float NextRadarListRefreshTime;
var bool bRadarListReady;
var array<Rx_Building> CachedMapBuildings;
var WorldInfo CachedBuildingWorld;
var float NextBuildingCacheTime;
var bool bBuildingListReady;
var WorldInfo CachedMapInfoWorld;
var float LayoutGlobalScale;
var float LayoutHorizontalOffset;
var float LayoutVerticalOffset;
var float LayoutHorizontalSafeZone;
var float LayoutVerticalSafeZone;
var float LayoutMinimapScale;
var float LayoutOverviewScale;
var float LayoutTerrainScale;

function SetLayout(float GlobalScale, float HorizontalOffset, float VerticalOffset,
	float HorizontalSafeZone, float VerticalSafeZone, float InMinimapScale,
	float InOverviewScale, float InTerrainScale)
{
	LayoutGlobalScale=GlobalScale;
	LayoutHorizontalOffset=HorizontalOffset;
	LayoutVerticalOffset=VerticalOffset;
	LayoutHorizontalSafeZone=HorizontalSafeZone;
	LayoutVerticalSafeZone=VerticalSafeZone;
	LayoutMinimapScale=InMinimapScale;
	LayoutOverviewScale=InOverviewScale;
	LayoutTerrainScale=InTerrainScale;
}

function Update(float DeltaTime, Rx_HUD HUD)
{
	Super.Update(DeltaTime, HUD);
	if(!bMapFontRenderInfoReady && Canvas!=None)
	{
		MapFontRenderInfo = Canvas.CreateFontRenderInfo(false,true);
		bMapFontRenderInfoReady=true;
	}
	if(HUD.WorldInfo!=None && CachedMapInfoWorld!=HUD.WorldInfo)
	{
		CachedMapInfoWorld=HUD.WorldInfo;
		RadarArt.Length=0;
		ReadyArtCount=0;
		MapInfo = Rx_MapInfo(HUD.WorldInfo.GetMapInfo());
		bRadarListReady=false;
		bBuildingListReady=false;
	}
	if(MapInfo != None && MapInfo.MapTexture != None && MapInfo.MapMaterialInstance == None)
		MapInfo.FindObjectives();
}

function DrawMinimap(Pawn CenterPawn)
{
	local float S;
	local rotator MapRotation;

	if(!CanDrawMap(CenterPawn))
		return;

	S = GetMapUIScale(false);
	MinimapSize = FClamp(Canvas.SizeY*0.245*LayoutGlobalScale*LayoutMinimapScale,
		150*S, 244*S);
	MinimapX = (14+LayoutHorizontalSafeZone+LayoutHorizontalOffset)*S;
	MinimapY = Canvas.SizeY-MinimapSize-(12+LayoutVerticalSafeZone-LayoutVerticalOffset)*S;
	MinimapWorldRange = GetMinimapRange();

	DrawMapFrame(MinimapX,MinimapY,MinimapSize,MinimapSize);
	Canvas.PushMaskRegion(MinimapX+2*S,MinimapY+2*S,MinimapSize-4*S,MinimapSize-4*S);

	MapInfo.ActualMapCenter = CenterPawn.Location;
	MapInfo.RadarRange = MinimapWorldRange;
	MapInfo.RadarWidth = MinimapSize;
	MapInfo.CenterPos.X = MinimapX+MinimapSize*0.5;
	MapInfo.CenterPos.Y = MinimapY+MinimapSize*0.5;
	MapInfo.MapScale = 1.5*MinimapSize/MapInfo.DefaultMapSize;
	// The minimap is relative to the current view. Its contacts are
	// projected by GetMinimapMarkerPosition, independently of UTMapInfo.
	MapRotation.Yaw = RenxHud.PlayerOwner.Rotation.Yaw;
	MapInfo.ChangeMapRotation(MapRotation);
	if(HasTerrain())
		DrawSquareMinimapImage(CenterPawn);
	else
		DrawRadarGrid(MinimapX,MinimapY,MinimapSize,false);

	DrawRadarActors(CenterPawn,false);
	DrawPlayerMarker(CenterPawn,false);
	Canvas.PopMaskRegion();
	DrawCompassTicks();
}

function DrawOverview(Pawn CenterPawn, float X, float Y, float Size)
{
	local rotator MapRotation;
	local float OverviewZoom, ContentScale, DrawSize, DrawX, DrawY;

	if(!CanDrawMap(CenterPawn,true))
		return;

	OverviewX = X;
	OverviewY = Y;
	OverviewSize = Size;
	DrawMapFrame(X,Y,Size,Size);
	Canvas.PushMaskRegion(X+2,Y+2,Size-4,Size-4);

	// Enlarge the complete tactical-map coordinate space inside its existing
	// frame. Terrain and markers share DrawSize, so their registration stays
	// exact while unused authored margins are pushed outside the mask.
	ContentScale=HasTerrain() ? 1.22*LayoutTerrainScale : 1.0;
	DrawSize=Size*ContentScale;
	DrawX=X-(DrawSize-Size)*0.5;
	DrawY=Y-(DrawSize-Size)*0.5;
	OverviewZoom = GetOverviewZoom();
	MapInfo.ActualMapCenter = MapInfo.MapCenter;
	// The old overview's IconMatrix used MinimapNormalZoom /
	// (2 * MinimapCurrentZoom), and the authored OverviewScale affected the
	// whole map container. Keep the terrain and every marker in that same
	// coordinate space.
	MapInfo.RadarRange = MapInfo.MapExtent/OverviewZoom;
	MapInfo.RadarWidth = DrawSize;
	MapInfo.CenterPos.X = X+Size*0.5;
	MapInfo.CenterPos.Y = Y+Size*0.5;
	MapInfo.MapScale = 1.5*DrawSize/MapInfo.DefaultMapSize;
	// UTMapInfo projects world +X onto screen +X at zero yaw. Advance its
	// axes a quarter turn to put authored north at the top of the image.
	MapRotation.Yaw = OverviewNorthYaw()+16384;
	MapInfo.ChangeMapRotation(MapRotation);
	if(HasTerrain())
		MapInfo.DrawMapImage(Canvas,DrawX,DrawY,DrawSize,DrawSize,0,1.0/OverviewZoom);
	else
		DrawRadarGrid(X,Y,Size,true);

	// Free camera and the respawn interval have no team visibility origin.
	if(CenterPawn!=None)
		DrawRadarActors(CenterPawn,true);
	DrawOverviewSilos();
	if(CenterPawn!=None)
		DrawPlayerMarker(CenterPawn,true);
	Canvas.PopMaskRegion();
	DrawOverviewCompass();
}

function bool HasTerrain()
{
	return MapInfo.MapTexture!=None && MapInfo.MapMaterialInstance!=None;
}

// Some playable SDK maps have radar coordinates but no authored terrain.
// Keep the same projection, clipping and actor visibility on a neutral grid.
function DrawRadarGrid(float X, float Y, float Size, bool bOverview)
{
	local int I, Divisions;
	local float Step, S;

	Divisions = bOverview ? 16 : 8;
	Step = Size/Divisions;
	for(I=1; I<Divisions; ++I)
	{
		Canvas.SetDrawColor(103,184,207,(I==Divisions/2) ? 92 : 37);
		Canvas.SetPos(Round(X+I*Step),Y);
		Canvas.DrawRect(1,Size);
		Canvas.SetPos(X,Round(Y+I*Step));
		Canvas.DrawRect(Size,1);
	}
	if(bOverview)
	{
		S = GetMapUIScale(true);
		DrawSmallText("RADAR  /  NO TERRAIN IMAGE",X+12*S,Y+10*S,0,true);
	}
}

function bool CanDrawMap(Pawn CenterPawn, optional bool bOverview)
{
	return Canvas != None
		&& RenxHud != None
		&& MapInfo != None
		&& (bOverview || CenterPawn != None)
		&& MapInfo.MapExtent > 0;
}

function float GetMinimapRange()
{
	local float LegacyPixelsPerUU;

	// Scaleform positioned blips in a 2*MinimapRadius logical-pixel square
	// using MinimapScale / MinimapCurrentZoom pixels per world unit. Convert
	// that exact calibration into the Canvas radar range. The previous
	// MapExtent-derived approximation showed most of the level at once.
	if(MapInfo.MinimapScale > 0 && MapInfo.MinimapCurrentZoom > 0
		&& MapInfo.MinimapRadius > 0)
	{
		LegacyPixelsPerUU = MapInfo.MinimapScale/float(MapInfo.MinimapCurrentZoom);
		return (2.0*MapInfo.MinimapRadius)/LegacyPixelsPerUU;
	}
	return MapInfo.MapExtent*0.15;
}

function float GetOverviewZoom()
{
	// OverviewScale is the authored full-map zoom. Do not multiply it by the
	// rotating minimap's legacy 44/(2*32) factor: the terrain material does not
	// use that factor, so doing so pulls markers toward the center.
	return FClamp(float(MapInfo.OverviewScale),1.0,4.0);
}

function DrawSquareMinimapImage(Pawn CenterPawn)
{
	local float Overscan, DrawSize, DrawX, DrawY, BackgroundScale;
	local int PlayerYaw;

	if(MapInfo.MapTexture==None || MapInfo.MapMaterialInstance==None)
		return;

	// UDK's map material has the correct authored translation/rotation, but
	// includes a circular mask. Draw it larger than the square's diagonal and
	// compensate its texture zoom: the mask edge stays outside all four
	// corners while the visible map keeps the legacy player-centered scale.
	Overscan=1.50;
	DrawSize=MinimapSize*Overscan;
	DrawX=MinimapX-(DrawSize-MinimapSize)*0.5;
	DrawY=MinimapY-(DrawSize-MinimapSize)*0.5;
	BackgroundScale=(MinimapWorldRange/MapInfo.MapExtent)*Overscan;
	PlayerYaw=RenxHud.PlayerOwner.Rotation.Yaw & 65535;
	MapInfo.DrawMapImage(Canvas,DrawX,DrawY,DrawSize,DrawSize,
		PlayerYaw-OverviewNorthYaw(),BackgroundScale);
}

function DrawRadarActors(Pawn CenterPawn, bool bOverview)
{
	local int I;

	if(!bRadarListReady || CachedRadarWorld!=RenxHud.WorldInfo
		|| RenxHud.WorldInfo.TimeSeconds>=NextRadarListRefreshTime)
		RefreshRadarActorCache();

	for(I=0;I<CachedRadarPawns.Length;++I)
		if(CachedRadarPawns[I]!=None && CachedRadarPawns[I]!=CenterPawn)
			DrawRadarActor(CachedRadarPawns[I],CenterPawn,bOverview);
	for(I=0;I<CachedRadarActors.Length;++I)
		if(CachedRadarActors[I]!=None)
			DrawRadarActor(CachedRadarActors[I],CenterPawn,bOverview);
}

function RefreshRadarActorCache()
{
	local Actor A;
	local Pawn P;

	CachedRadarPawns.Length=0;
	CachedRadarActors.Length=0;
	CachedRadarWorld=RenxHud.WorldInfo;
	for(P=RenxHud.WorldInfo.PawnList;P!=None;P=P.NextPawn)
		if(RxIfc_RadarMarker(P)!=None)
			CachedRadarPawns.AddItem(P);
	foreach RenxHud.WorldInfo.DynamicActors(class'Actor',A,class'RxIfc_RadarMarker')
		if(Pawn(A)==None)
			CachedRadarActors.AddItem(A);
	NextRadarListRefreshTime=RenxHud.WorldInfo.TimeSeconds+0.25;
	bRadarListReady=true;
}

function int OverviewNorthYaw()
{
	return Round(MapInfo.MapYaw*182.044444);
}

// Radar textures point up at yaw zero. Use the bearing of the top of the
// image, not UTMapInfo.CurrentMapRotYaw (the bearing of its right edge).
function int MarkerYaw(int WorldYaw, bool bOverview)
{
	return WorldYaw - (bOverview ? OverviewNorthYaw() : RenxHud.PlayerOwner.Rotation.Yaw);
}

function DrawRadarActor(Actor A, Pawn CenterPawn, bool bOverview)
{
	local RxIfc_RadarMarker Marker;
	local vector MapPos;
	local Texture IconTexture;
	local float IconSize;
	local Color IconColor;
	local bool bVehicle;
	local int IconType, IconYaw;

	if(A==None || A==CenterPawn || Rx_PRI(A)!=None)
		return;

	Marker=RxIfc_RadarMarker(A);
	if(Marker==None || !ShouldDrawMarker(A,Marker,CenterPawn,bOverview))
		return;

	if(bOverview)
		MapPos=MapInfo.UpdateHUDLocation(Marker.GetRadarActorLocation());
	else if(!GetMinimapMarkerPosition(Marker.GetRadarActorLocation(),CenterPawn,MapPos))
		return;

	IconType=Marker.GetRadarIconType();
	bVehicle=IconType==1 && Rx_Weapon_DeployedBeacon(A)==None;
	IconSize=GetMarkerSize(A,bOverview);
	if(A.GetTeamNum()==TEAM_GDI)
		IconColor=bVehicle ? MakeColor(255,239,103,255) : MakeColor(255,245,135,255);
	else if(A.GetTeamNum()==TEAM_NOD)
		IconColor=bVehicle ? MakeColor(255,119,103,255) : MakeColor(255,145,135,255);
	else
		IconColor=bVehicle ? ColorWhite : MakeColor(165,255,235,255);
	if(Marker.GetUseSquadMarker(CenterPawn.GetTeamNum(),0))
	{
		IconColor=MakeColor(165,255,235,255);
		IconSize*=1.25;
	}

	// Solid shapes keep the smaller contacts legible even at 75% HUD scale.
	if(IconType==0)
	{
		DrawHexMarker(MapPos.X,MapPos.Y,FMax(1.75,IconSize*0.50),IconColor);
		return;
	}

	IconTexture=Marker.GetMinimapIconTexture();
	if(bVehicle)
		IconYaw=MarkerYaw(Marker.GetRadarActorRotation().Yaw,bOverview);
	if(IconTexture==None)
		IconTexture=GetFallbackIcon(A,CenterPawn);
	if(IconTexture!=None)
		DrawRadarIcon(IconTexture,MapPos,IconYaw,IconSize,IconColor,bVehicle);
	else
		DrawHexMarker(MapPos.X,MapPos.Y,IconSize*0.42,IconColor);
}

// DrawRotatedTile accepts only byte colors. Bake a brighter linear tint
// into the dark stock sprites when a new texture first appears. Opaque
// writes preserve the source alpha instead of blending over a black tile.
function PaintRadarArt(Canvas C)
{
	local int I;
	local LinearColor Gain;
	local Texture Art;

	Gain.R=12;
	Gain.G=12;
	Gain.B=12;
	Gain.A=1.75;
	C.SetDrawColor(255,255,255,255);
	for(I=0; I<RadarArt.Length; ++I)
	{
		Art=RadarArt[I];
		C.SetPos((I%RadarColumns)*RadarCell,(I/RadarColumns)*RadarCell);
		C.DrawTile(Art,RadarCell,RadarCell,0,0,Art.GetSurfaceWidth(),Art.GetSurfaceHeight(),
			Gain,false,BLEND_Opaque);
	}
	ReadyArtCount=RadarArt.Length;
}

function int RadarArtIndex(Texture Art)
{
	local int I;

	if(bAtlasUnavailable)
		return INDEX_NONE;
	if(RadarAtlas==None)
	{
		RadarAtlas=ScriptedTexture(class'ScriptedTexture'.static.Create(RadarColumns*RadarCell,RadarColumns*RadarCell));
		if(RadarAtlas==None)
		{
			bAtlasUnavailable=true;
			return INDEX_NONE;
		}
		RadarAtlas.Render=PaintRadarArt;
	}
	I=RadarArt.Find(Art);
	if(I==INDEX_NONE && RadarArt.Length<RadarColumns*RadarColumns)
	{
		RadarArt.AddItem(Art);
		RadarAtlas.bNeedsUpdate=true;
	}
	// Use the original until the next render tick, and for any custom art
	// beyond the fixed atlas capacity.
	return I<ReadyArtCount ? I : INDEX_NONE;
}

function DrawRadarIcon(Texture Art, vector P, int Yaw, float Size, Color Tint, bool bVehicle)
{
	local rotator R;
	local float UnderlaySize, U, V, W, H;
	local int I;

	R.Yaw=Yaw;
	if(bVehicle)
		I=RadarArtIndex(Art);
	if(bVehicle && I!=INDEX_NONE)
	{
		Art=RadarAtlas;
		U=(I%RadarColumns)*RadarCell;
		V=(I/RadarColumns)*RadarCell;
		W=RadarCell;
		H=RadarCell;
		UnderlaySize=Size*1.16;
		Canvas.SetDrawColor(2,10,16,235);
	}
	else
	{
		W=Art.GetSurfaceWidth();
		H=Art.GetSurfaceHeight();
		UnderlaySize=bVehicle ? Size : Size*1.42;
		Canvas.SetDrawColor(Tint.R,Tint.G,Tint.B,bVehicle ? 220 : 105);
	}
	Canvas.SetPos(P.X-UnderlaySize*0.5,P.Y-UnderlaySize*0.5);
	Canvas.DrawRotatedTile(Art,R,UnderlaySize,UnderlaySize,U,V,W,H);
	Canvas.SetDrawColor(Tint.R,Tint.G,Tint.B,Tint.A);
	Canvas.SetPos(P.X-Size*0.5,P.Y-Size*0.5);
	Canvas.DrawRotatedTile(Art,R,Size,Size,U,V,W,H);
}

function DrawHexMarker(float X, float Y, float Radius, Color C)
{
	local float HalfRadius, HexY;

	if(WhiteTexture==None)
		return;
	if(InfantryHexTriangles.Length!=6)
		InfantryHexTriangles.Length=6;
	HalfRadius=Radius*0.5;
	HexY=Radius*0.8660254;

	InfantryHexTriangles[0].V0_Pos.X=X; InfantryHexTriangles[0].V0_Pos.Y=Y;
	InfantryHexTriangles[0].V1_Pos.X=X+Radius; InfantryHexTriangles[0].V1_Pos.Y=Y;
	InfantryHexTriangles[0].V2_Pos.X=X+HalfRadius; InfantryHexTriangles[0].V2_Pos.Y=Y+HexY;
	InfantryHexTriangles[1].V0_Pos.X=X; InfantryHexTriangles[1].V0_Pos.Y=Y;
	InfantryHexTriangles[1].V1_Pos.X=X+HalfRadius; InfantryHexTriangles[1].V1_Pos.Y=Y+HexY;
	InfantryHexTriangles[1].V2_Pos.X=X-HalfRadius; InfantryHexTriangles[1].V2_Pos.Y=Y+HexY;
	InfantryHexTriangles[2].V0_Pos.X=X; InfantryHexTriangles[2].V0_Pos.Y=Y;
	InfantryHexTriangles[2].V1_Pos.X=X-HalfRadius; InfantryHexTriangles[2].V1_Pos.Y=Y+HexY;
	InfantryHexTriangles[2].V2_Pos.X=X-Radius; InfantryHexTriangles[2].V2_Pos.Y=Y;
	InfantryHexTriangles[3].V0_Pos.X=X; InfantryHexTriangles[3].V0_Pos.Y=Y;
	InfantryHexTriangles[3].V1_Pos.X=X-Radius; InfantryHexTriangles[3].V1_Pos.Y=Y;
	InfantryHexTriangles[3].V2_Pos.X=X-HalfRadius; InfantryHexTriangles[3].V2_Pos.Y=Y-HexY;
	InfantryHexTriangles[4].V0_Pos.X=X; InfantryHexTriangles[4].V0_Pos.Y=Y;
	InfantryHexTriangles[4].V1_Pos.X=X-HalfRadius; InfantryHexTriangles[4].V1_Pos.Y=Y-HexY;
	InfantryHexTriangles[4].V2_Pos.X=X+HalfRadius; InfantryHexTriangles[4].V2_Pos.Y=Y-HexY;
	InfantryHexTriangles[5].V0_Pos.X=X; InfantryHexTriangles[5].V0_Pos.Y=Y;
	InfantryHexTriangles[5].V1_Pos.X=X+HalfRadius; InfantryHexTriangles[5].V1_Pos.Y=Y-HexY;
	InfantryHexTriangles[5].V2_Pos.X=X+Radius; InfantryHexTriangles[5].V2_Pos.Y=Y;
	Canvas.DrawTris(WhiteTexture,InfantryHexTriangles,C);
}

function bool GetMinimapMarkerPosition(vector WorldLocation, Pawn CenterPawn,
	out vector MapPos)
{
	local vector Delta;
	local float F, PixelsPerUU, LocalX, LocalY, HalfSize;

	if(MinimapWorldRange<=0)
		return false;

	// This is Rx_GFxMinimap's IconMatrix reduced to one player-relative
	// transform. MapYaw and UTMapInfo's rotation axes are intentionally absent:
	// applying either here would rotate marker positions a second time.
	Delta=WorldLocation-CenterPawn.Location;
	F=-float((RenxHud.PlayerOwner.Rotation.Yaw+16384) & 65535)*(Pi/32768.0);
	PixelsPerUU=MinimapSize/MinimapWorldRange;
	LocalX=(Delta.X*Cos(F)-Delta.Y*Sin(F))*PixelsPerUU;
	LocalY=(Delta.X*Sin(F)+Delta.Y*Cos(F))*PixelsPerUU;
	HalfSize=MinimapSize*0.5-3*GetMapUIScale(false);
	if(Abs(LocalX)>HalfSize || Abs(LocalY)>HalfSize)
		return false;
	MapPos.X=MapInfo.CenterPos.X+LocalX;
	MapPos.Y=MapInfo.CenterPos.Y+LocalY;
	MapPos.Z=0;
	return true;
}

function bool ShouldDrawMarker(Actor A, RxIfc_RadarMarker Marker, Pawn CenterPawn, bool bOverview)
{
	local bool bEnemy, bSpotted;

	if(Pawn(A) != None && Pawn(A).Health <= 0)
		return false;
	if(Rx_Pawn(A) != None && Rx_Pawn(A).DrivenVehicle != None)
		return false;

	bEnemy = IsEnemy(A,CenterPawn);
	bSpotted = RenxHud.SpotTargets.Find(A) != INDEX_NONE;
	if(bEnemy && !RenxHud.PlayerOwner.IsSpectating())
	{
		// A direct Q spot is authoritative for its normal ten-second lifetime,
		// including enemy vehicles that would otherwise fail stealth/radar
		// visibility checks.
		if(A.IsInState('Stealthed'))
			return false;
		if(Marker.GetRadarVisibility() != 2
			&& !Marker.ForceVisible()
			&& !bSpotted
			&& (RenxHud.TargetingBox == None
				|| RenxHud.TargetingBox.TargetedActor == None
				|| RenxHud.TargetingBox.TargetedActor.GetActualTarget() != A))
			return false;
	}

	return true;
}

function DrawPlayerMarker(Pawn CenterPawn, bool bOverview)
{
	local vector P, Forward, Side;
	local rotator Bearing;
	local float S, Gap;
	local Rx_Vehicle Vehicle;
	local Texture Art;
	local Color Edge, Mint;

	P = bOverview ? MapInfo.UpdateHUDLocation(CenterPawn.Location) : MapInfo.CenterPos;
	S = FMax(0.72,GetMapUIScale(bOverview));
	Edge = MakeColor(1,19,26,255);
	Mint = MakeColor(72,255,214,255);

	// The needle tracks the camera even when looking across a vehicle's
	// hull. The rotating radar already faces the camera, so it stays upright.
	Bearing.Yaw = MarkerYaw(RenxHud.PlayerOwner.Rotation.Yaw,bOverview)-16384;
	Forward = Vector(Bearing)*S;
	Side.X = -Forward.Y;
	Side.Y = Forward.X;
	Vehicle = Rx_Vehicle(CenterPawn);
	if(Vehicle!=None)
	{
		Art = Vehicle.GetMinimapIconTexture();
		if(Art==None)
			Art = PlayerVehicleIcon;
	}
	if(Art!=None)
	{
		DrawRadarIcon(Art,P,MarkerYaw(Vehicle.GetRadarActorRotation().Yaw,bOverview),
			25*S,Mint,true);
		Gap = 7;
	}
	else
	{
		DrawHexMarker(P.X,P.Y,5.1*S,Edge);
		DrawHexMarker(P.X,P.Y,3.7*S,Mint);
		DrawHexMarker(P.X,P.Y,2.1*S,ColorWhite);
	}

	// A dark keyline and a bright, tapered needle keep the location and
	// the look direction distinct against both light and dark terrain.
	P += Forward*Gap;
	DrawNeedle(P+Forward*19, P+Forward*6.5, P+Forward*3.5, Side*6, Edge);
	DrawNeedle(P+Forward*16, P+Forward*7.2, P+Forward*5, Side*4.2, Mint);
}

function DrawNeedle(vector Tip, vector Shoulder, vector Tail, vector Wing, Color C)
{
	local vector Left, Right;

	if(WhiteTexture==None)
		return;
	Left=Shoulder-Wing;
	Right=Shoulder+Wing;
	if(NeedleTriangles.Length!=2)
		NeedleTriangles.Length=2;
	NeedleTriangles[0].V0_Pos.X=Tip.X;   NeedleTriangles[0].V0_Pos.Y=Tip.Y;
	NeedleTriangles[0].V1_Pos.X=Right.X; NeedleTriangles[0].V1_Pos.Y=Right.Y;
	NeedleTriangles[0].V2_Pos.X=Tail.X;  NeedleTriangles[0].V2_Pos.Y=Tail.Y;
	NeedleTriangles[1].V0_Pos=NeedleTriangles[0].V0_Pos;
	NeedleTriangles[1].V1_Pos=NeedleTriangles[0].V2_Pos;
	NeedleTriangles[1].V2_Pos.X=Left.X;  NeedleTriangles[1].V2_Pos.Y=Left.Y;
	Canvas.DrawTris(WhiteTexture,NeedleTriangles,C);
}

// Other buildings have dedicated status rows. Capture silos stay on the
// map, with ownership indicated by a small pip beside the original art.
function DrawOverviewSilos()
{
	local Rx_Building B;
	local int I;
	local vector P;
	local Color C;
	local float Size;

	RefreshBuildingCache();
	for(I=0;I<CachedMapBuildings.Length;++I)
	{
		B=CachedMapBuildings[I];
		if(Rx_Building_Silo(B)==None || !IsBuildingReady(B))
			continue;
		Size=(B.bSignificant ? 11 : 8)*GetMapUIScale(true);
		P=MapInfo.UpdateHUDLocation(B.Location);
		C=B.GetTeamNum()==TEAM_GDI ? GDIColor() : (B.GetTeamNum()==TEAM_NOD ? NodColor() : ColorWhite);
		if(B.IconTexture!=None)
		{
			Canvas.SetDrawColor(255,255,255,B.IsDestroyed() ? 90 : 255);
			Canvas.SetPos(P.X-Size,P.Y-Size);
			Canvas.DrawTile(B.IconTexture,Size*2,Size*2,0,0,
				B.IconTexture.GetSurfaceWidth(),B.IconTexture.GetSurfaceHeight());
			if(B.GetTeamNum()>TEAM_NOD || B.IsDestroyed())
				continue;
			P.X+=Size*0.84;
			P.Y+=Size*0.84;
		}
		DrawHexMarker(P.X,P.Y,Size*0.45,MakeColor(2,6,9,230));
		DrawHexMarker(P.X,P.Y,Size*0.33,C);
	}
}

function RefreshBuildingCache()
{
	local Rx_Building B;

	if(bBuildingListReady && CachedBuildingWorld==RenxHud.WorldInfo
		&& RenxHud.WorldInfo.TimeSeconds<NextBuildingCacheTime)
		return;
	CachedMapBuildings.Length=0;
	CachedBuildingWorld=RenxHud.WorldInfo;
	foreach RenxHud.WorldInfo.AllActors(class'Rx_Building',B)
		CachedMapBuildings.AddItem(B);
	NextBuildingCacheTime=RenxHud.WorldInfo.TimeSeconds+1.0;
	bBuildingListReady=true;
}

function DrawOverviewCompass()
{
	local float S, Pad;

	S=GetMapUIScale(true);
	Pad=4*S;
	DrawSmallText("N",OverviewX+OverviewSize*0.5,OverviewY+Pad,1,true);
	DrawSmallText("S",OverviewX+OverviewSize*0.5,OverviewY+OverviewSize-19*S,1,true);
	DrawSmallText("W",OverviewX+Pad,OverviewY+OverviewSize*0.5-8*S,0,true);
	DrawSmallText("E",OverviewX+OverviewSize-Pad,OverviewY+OverviewSize*0.5-8*S,2,true);
}

function bool IsBuildingReady(Rx_Building B)
{
	if(B==None)
		return false;
	if(Rx_Building_Airstrip(B)!=None)
		return Rx_Building_Airstrip(B).AirTowerInternals!=None;
	return B.BuildingInternals!=None;
}

function string Heading(int Index)
{
	switch(Index&7)
	{
		case 0: return "N";
		case 1: return "NE";
		case 2: return "E";
		case 3: return "SE";
		case 4: return "S";
		case 5: return "SW";
		case 6: return "W";
	}
	return "NW";
}

function DrawCompassTicks()
{
	local float S, X, Y, TickX, Degrees, Center, TickHeight;
	local int I, Step;
	local string Bearing;

	S = GetMapUIScale(false);
	X = MinimapX+MinimapSize*0.5;
	Y = MinimapY+2*S;
	Degrees = float(MarkerYaw(RenxHud.PlayerOwner.Rotation.Yaw,true) & 65535)*360.0/65536.0;
	Center = Degrees/15;
	Step = Round(Center);
	Canvas.SetDrawColor(4,13,22,173);
	Canvas.SetPos(MinimapX+2*S,Y);
	Canvas.DrawRect(MinimapSize-4*S,22*S);
	for(I=Step-6; I<=Step+6; ++I)
	{
		TickX = X+(I-Center)*MinimapSize/12.5;
		if(TickX<MinimapX+6*S || TickX>MinimapX+MinimapSize-6*S)
			continue;
		TickHeight = I%3==0 ? 6*S : 3*S;
		Canvas.SetDrawColor(171,217,230,215);
		Canvas.SetPos(Round(TickX),Y+22*S-TickHeight);
		Canvas.DrawRect(FMax(1,S),TickHeight);
		if(I%3==0 && Abs(TickX-X)>34*S && Abs(TickX-X)<MinimapSize*0.5-12*S)
			DrawSmallText(Heading((I+24)/3),TickX,Y,1);
	}
	Bearing = Right("00"$string(int(Degrees)),3);
	DrawSmallText(Heading(Round(Degrees/45))@" "$Bearing,X,Y,1);
	Canvas.SetDrawColor(122,255,237,255);
	Canvas.SetPos(X-S,Y+16*S);
	Canvas.DrawRect(FMax(2,2*S),8*S);
}

function DrawMapFrame(float X, float Y, float W, float H)
{
	Canvas.SetDrawColor(2,8,13,218);
	Canvas.SetPos(X,Y);
	Canvas.DrawRect(W,H);
	Canvas.SetDrawColor(118,176,197,105);
	Canvas.SetPos(X,Y);
	Canvas.DrawBox(W,H);
}

function DrawSmallText(string Text, float X, float Y, byte Alignment,
	optional bool bOverview=false)
{
	local float XL,YL,S;

	Canvas.Font = class'Rx_HUD_CanvasView'.default.MenuFont;
	Canvas.TextSize("Ag",XL,YL);
	S = FMax(10,16*GetMapUIScale(bOverview))/FMax(1,YL);
	if(Alignment!=0)
	{
		Canvas.TextSize(Text,XL,YL,S,S);
		if(Alignment == 1)
			X -= XL*0.5;
		else if(Alignment == 2)
			X -= XL;
	}
	Canvas.SetDrawColor(235,245,255,255);
	Canvas.SetPos(X,Y);
	Canvas.DrawText(Text,false,S,S,MapFontRenderInfo);
}

function bool IsEnemy(Actor A, Pawn CenterPawn)
{
	return (A.GetTeamNum() == TEAM_GDI || A.GetTeamNum() == TEAM_NOD)
		&& A.GetTeamNum() != CenterPawn.GetTeamNum();
}

function float GetMarkerSize(Actor A, bool bOverview)
{
	local float S;

	S = GetMapUIScale(bOverview);
	// The defence sprites have more transparent padding than vehicles.
	if(Rx_Defence(A)!=None || Rx_Defence_Emplacement(A)!=None)
		return (bOverview ? 26 : 24)*FMax(0.72,S);
	if(Rx_Vehicle(A)!=None)
		return (bOverview ? 23 : 21)*FMax(0.72,S);
	if(Rx_Weapon_DeployedBeacon(A) != None)
		return (bOverview ? 13 : 15)*S;
	return (bOverview ? 8 : 6)*S;
}

function Texture GetFallbackIcon(Actor A, Pawn CenterPawn)
{
	if(Rx_Vehicle(A) != None)
	{
		if(IsEnemy(A,CenterPawn))
			return VehicleEnemyIcon;
		if(A.GetTeamNum() == CenterPawn.GetTeamNum())
			return VehicleFriendlyIcon;
		return VehicleNeutralIcon;
	}
	if(IsEnemy(A,CenterPawn))
		return InfantryEnemyIcon;
	if(A.GetTeamNum() == CenterPawn.GetTeamNum())
		return InfantryFriendlyIcon;
	return InfantryNeutralIcon;
}

function float GetResolutionScale()
{
	return FClamp(Canvas.SizeY/720.0,0.67,1.5);
}

function float GetMapUIScale(bool bOverview)
{
	return GetResolutionScale()*LayoutGlobalScale
		*(bOverview ? LayoutOverviewScale : LayoutMinimapScale);
}

function Color GDIColor()
{
	local Color C;
	C.R=255; C.G=198; C.B=0; C.A=255;
	return C;
}

function Color NodColor()
{
	local Color C;
	C.R=240; C.G=45; C.B=35; C.A=255;
	return C;
}

DefaultProperties
{
	LayoutGlobalScale=1.0
	LayoutMinimapScale=1.0
	LayoutOverviewScale=1.0
	LayoutTerrainScale=1.0
	WhiteTexture=Texture2D'EngineResources.WhiteSquareTexture'
	// Reuse the filtered legacy blip artwork for Canvas fallbacks instead of
	// drawing stepped procedural rectangles. Team color is applied at draw time.
	VehicleFriendlyIcon=Texture2D'RenxHud.T_Radar_Blip_Vehicle_Neutral'
	VehicleEnemyIcon=Texture2D'RenxHud.T_Radar_Blip_Vehicle_Neutral'
	VehicleNeutralIcon=Texture2D'RenxHud.T_Radar_Blip_Vehicle_Neutral'
	InfantryFriendlyIcon=Texture2D'RenxHud.T_Radar_Blip_Infantry_Player'
	InfantryEnemyIcon=Texture2D'RenxHud.T_Radar_Blip_Infantry_Player'
	InfantryNeutralIcon=Texture2D'RenxHud.T_Radar_Blip_Infantry_Player'
	PlayerVehicleIcon=Texture2D'RenxHud.T_Radar_Blip_Vehicle_Player'
}
