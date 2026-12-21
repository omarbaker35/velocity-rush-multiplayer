class_name I18n
extends RefCounted
## Runtime translations keyed by the English source string. Godot auto-translates Control text, and
## code uses tr(). Add a language by adding a column here and an entry in Settings.LANGUAGES.

const STRINGS := {
	"PLAY": ["JUGAR", "JOUER"],
	"MULTIPLAYER": ["MULTIJUGADOR", "MULTIJOUEUR"],
	"CHARACTER SELECT": ["PERSONAJES", "PERSONNAGES"],
	"LEVEL SELECT": ["NIVELES", "NIVEAUX"],
	"AI ASSISTANT": ["ASISTENTE IA", "ASSISTANT IA"],
	"PROFILE": ["PERFIL", "PROFIL"],
	"SETTINGS": ["AJUSTES", "PARAMÈTRES"],
	"EXIT": ["SALIR", "QUITTER"],
	"‹  BACK": ["‹  VOLVER", "‹  RETOUR"],
	"SELECT": ["ELEGIR", "CHOISIR"],
	"SELECTED": ["ELEGIDO", "CHOISI"],
	"START RACE": ["INICIAR CARRERA", "LANCER LA COURSE"],
	"LOCKED": ["BLOQUEADO", "VERROUILLÉ"],
	"CPU RIVALS": ["RIVALES CPU", "RIVAUX CPU"],
	"RESUME": ["CONTINUAR", "REPRENDRE"],
	"RESTART": ["REINICIAR", "RECOMMENCER"],
	"QUIT TO MENU": ["SALIR AL MENÚ", "MENU PRINCIPAL"],
	"PAUSED": ["PAUSA", "PAUSE"],
	"REPLAY": ["REPETIR", "REJOUER"],
	"NEXT LEVEL": ["SIGUIENTE NIVEL", "NIVEAU SUIVANT"],
	"MAIN MENU": ["MENÚ PRINCIPAL", "MENU PRINCIPAL"],
	"AUDIO": ["AUDIO", "AUDIO"],
	"VIDEO": ["VÍDEO", "VIDÉO"],
	"CONTROLS": ["CONTROLES", "COMMANDES"],
	"ACCESSIBILITY": ["ACCESIBILIDAD", "ACCESSIBILITÉ"],
	"LANGUAGE": ["IDIOMA", "LANGUE"],
	"Master Volume": ["Volumen general", "Volume principal"],
	"Music": ["Música", "Musique"],
	"Sound Effects": ["Efectos", "Effets sonores"],
	"Fullscreen": ["Pantalla completa", "Plein écran"],
	"V-Sync": ["Sincronización vertical", "Synchro verticale"],
	"Resolution": ["Resolución", "Résolution"],
	"Frame Limit": ["Límite de FPS", "Limite d'images"],
	"Show FPS": ["Mostrar FPS", "Afficher les FPS"],
	"Screen Shake": ["Vibración de pantalla", "Tremblement d'écran"],
	"Reduced Motion": ["Movimiento reducido", "Mouvements réduits"],
	"High-Contrast HUD": ["HUD de alto contraste", "HUD à contraste élevé"],
	"UI Scale": ["Escala de interfaz", "Échelle de l'interface"],
	"RESET CONTROLS": ["RESTABLECER", "RÉINITIALISER"],
	"Press a key…": ["Pulsa una tecla…", "Appuyez sur une touche…"],
	"QUICK MATCH": ["PARTIDA RÁPIDA", "PARTIE RAPIDE"],
	"CREATE ROOM": ["CREAR SALA", "CRÉER UN SALON"],
	"JOIN BY CODE": ["UNIRSE CON CÓDIGO", "REJOINDRE PAR CODE"],
	"PUBLIC ROOMS": ["SALAS PÚBLICAS", "SALONS PUBLICS"],
	"READY": ["LISTO", "PRÊT"],
	"NOT READY": ["NO LISTO", "PAS PRÊT"],
	"LEAVE ROOM": ["SALIR DE LA SALA", "QUITTER LE SALON"],
	"SIGN IN": ["INICIAR SESIÓN", "CONNEXION"],
	"CREATE ACCOUNT": ["CREAR CUENTA", "CRÉER UN COMPTE"],
	"PLAY AS GUEST": ["JUGAR COMO INVITADO", "JOUER EN INVITÉ"],
	"SIGN OUT": ["CERRAR SESIÓN", "DÉCONNEXION"],
	"LEADERBOARDS": ["CLASIFICACIONES", "CLASSEMENTS"],
	"ACHIEVEMENTS": ["LOGROS", "SUCCÈS"],
	"STATS": ["ESTADÍSTICAS", "STATISTIQUES"],
	"SEND": ["ENVIAR", "ENVOYER"],
	"RINGS": ["ANILLOS", "ANNEAUX"],
	"TIME": ["TIEMPO", "TEMPS"],
	"SCORE": ["PUNTOS", "SCORE"],
	"GO!": ["¡YA!", "PARTEZ !"],
	"FINISH!": ["¡META!", "ARRIVÉE !"],
	"RESULTS": ["RESULTADOS", "RÉSULTATS"],
	"WINNER": ["GANADOR", "VAINQUEUR"],
}

static func register() -> void:
	var langs := ["es", "fr"]
	for i in langs.size():
		var t := Translation.new()
		t.locale = langs[i]
		for key in STRINGS:
			t.add_message(key, STRINGS[key][i])
		TranslationServer.add_translation(t)
