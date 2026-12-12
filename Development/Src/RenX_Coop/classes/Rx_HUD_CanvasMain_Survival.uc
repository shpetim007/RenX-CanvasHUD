/** Survival replaces the round clock while a wave is counting down. */
class Rx_HUD_CanvasMain_Survival extends Rx_HUD_CanvasMain;

function MatchLabels(Rx_GRI GRI, out string GameState, out string TimerText)
{
	local Rx_GRI_Survival Survival;
	local int Seconds;

	Super.MatchLabels(GRI,GameState,TimerText);
	Survival = Rx_GRI_Survival(GRI);
	if(Survival==None || !GRI.bMatchHasBegun || GRI.bMatchIsOver)
		return;

	if(Survival.TimeUntilNextWave>0)
	{
		Seconds = FCeil(Survival.TimeUntilNextWave);
		GameState = "NEXT WAVE";
		TimerText = TwoDigits(Seconds/60)$":"$TwoDigits(Seconds%60);
	}
	else
		GameState = "WAVE "$Survival.WaveNumber;
}
