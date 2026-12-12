/**
 * Client-side selection for the main menu, gameplay HUD and pause menu.
 *
 * Values are loaded from UDKGame/Config/UDKRenegadeX.ini, whose defaults are
 * distributed through UDKGame/Config/DefaultRenegadeX.ini.
 */
class Rx_HUD_Config extends Object
	config(RenegadeX);

var config bool bUseCanvasHUD;

// Select once per HUD lifetime. Never change the renderer behind a live menu.
static function SelectCanvas(bool bEnabled)
{
	default.bUseCanvasHUD = bEnabled;
	StaticSaveConfig();
}
