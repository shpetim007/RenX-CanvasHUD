class Rx_Game_MainMenu extends Rx_Game;

var config String MainMenuMovieClass;
var Rx_GFxFrontEnd MainMenuMovie;

event InitGame( string Options, out string ErrorMessage )
{
	super.InitGame(Options, ErrorMessage);

	LANBroadcast.start(false);
}

function StartMatch()
{
	local Rx_Controller PC;
	local class<Rx_GFxFrontEnd> MovieClass;

	PC = Rx_Controller(GetALocalPlayerController());
	if(PC == None || Rx_HUD(PC.myHUD) == None || MainMenuMovie != None || Rx_HUD(PC.myHUD).CanvasFrontEnd != None)
		return;

	if(class'Rx_HUD_Config'.default.bUseCanvasHUD)
	{
		Rx_HUD(PC.myHUD).bShowHUD = true;
		Rx_HUD(PC.myHUD).CanvasFrontEnd = new class'Rx_HUD_CanvasFrontEnd';
		Rx_HUD(PC.myHUD).SetInputCursorActiveNoDelay(true);
		`log("Rx_HUD: using Canvas front end");
		return;
	}

	`log("Rx_HUD: using Scaleform/GFx front end");
	MovieClass = class<Rx_GFxFrontEnd>(DynamicLoadObject(MainMenuMovieClass,class'Class'));

	if(MovieClass != None)
	{
		Rx_HUD(PC.myHUD).bShowHUD = false;
		MainMenuMovie = new(PC) MovieClass;
		MainMenuMovie.SetTimingMode(TM_Real);
		MainMenuMovie.Start();

	}
}

DefaultProperties
{
	//bQuickStart = true;
	GameType = 0 // 0 = Rx_Game_MainMenu
}
