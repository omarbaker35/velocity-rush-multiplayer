# UI Structure — Velocity Rush
Every screen is a real Godot scene (`.tscn`) under `game/ui/scenes/`, opened below in the Godot editor (2D view, scene tree on the left). Scenes are loaded by `Router.make_screen(id)`; each has a script wired through `%UniqueName` nodes. See [UI_SCENES.md](UI_SCENES.md) for what is scene vs. still code-built.
> Note: custom-drawn components (logo, character previews, rings) are drawn at runtime and appear empty/small in the editor. Live views (race HUD, lobby room, signed-in profile) are still built in code.

## Boot

`game/ui/scenes/boot.tscn` — 7 nodes

![boot](ui/editor/boot.png)

<details><summary>Node tree</summary>

```
Boot (Control)
  Background (Control)
  Center (CenterContainer)
    Column (VBoxContainer)
      Logo (Control)
      PressPrompt (Label)
  VersionLabel (Label)
```
</details>

## Main Menu

`game/ui/scenes/main_menu.tscn` — 30 nodes

![main_menu](ui/editor/main_menu.png)

<details><summary>Node tree</summary>

```
MainMenu (Control)
  Background (Control)
  Content (MarginContainer)
    Root (VBoxContainer)
      Logo (Control)
      Middle (HBoxContainer)
        BoltHero (VBoxContainer)
          BoltPreview (Control)
          BoltName (Label)
          BoltTagline (Label)
          BoltTimer (Timer)
        Menu (VBoxContainer)
          PlayButton (Button)
          MultiplayerButton (Button)
          CharacterButton (Button)
          LevelsButton (Button)
          AiButton (Button)
          ProfileButton (Button)
          SettingsButton (Button)
          ExitButton (Button)
        UmbraHero (VBoxContainer)
          UmbraPreview (Control)
          UmbraName (Label)
          UmbraTagline (Label)
          UmbraTimer (Timer)
      Footer (HBoxContainer)
        ServerDot (ColorRect)
        StatusLabel (Label)
        Spacer (Control)
        VersionLabel (Label)
```
</details>

## Character Select

`game/ui/scenes/character_select.tscn` — 57 nodes

![character_select](ui/editor/character_select.png)

<details><summary>Node tree</summary>

```
CharacterSelect (Control)
  Background (Control)
  Content (MarginContainer)
    Root (VBoxContainer)
      Top (HBoxContainer)
        Header (HBoxContainer)
          Control (Control)
          VBoxContainer (VBoxContainer)
            ScreenTitle (Label)
            ScreenSubtitle (Label)
        Control (Control)
        BackButton (Button)
      Row (HBoxContainer)
        BoltCard (PanelContainer)
          VBoxContainer (VBoxContainer)
            BoltHead (HBoxContainer)
              BoltEmblem (Control)
              VBoxContainer (VBoxContainer)
                BoltName (Label)
                BoltSpecies (Label)
            HBoxContainer (HBoxContainer)
              BoltPreview (Control)
              VBoxContainer (VBoxContainer)
                BoltStatSpeed (HBoxContainer)
                BoltStatAccel (HBoxContainer)
                BoltStatControl (HBoxContainer)
                BoltStatJump (HBoxContainer)
                BoltTraits (Label)
            HSeparator (HSeparator)
            HBoxContainer2 (HBoxContainer)
              Label (Label)
              BoltAbilityName (Label)
            BoltAbilityText (Label)
            BoltDescription (Label)
            BoltSelectButton (Button)
        UmbraCard (PanelContainer)
          VBoxContainer (VBoxContainer)
            UmbraHead (HBoxContainer)
              UmbraEmblem (Control)
              VBoxContainer (VBoxContainer)
                UmbraName (Label)
                UmbraSpecies (Label)
            HBoxContainer (HBoxContainer)
              UmbraPreview (Control)
              VBoxContainer (VBoxContainer)
                UmbraStatSpeed (HBoxContainer)
                UmbraStatAccel (HBoxContainer)
                UmbraStatControl (HBoxContainer)
                UmbraStatJump (HBoxContainer)
                UmbraTraits (Label)
            HSeparator (HSeparator)
            HBoxContainer2 (HBoxContainer)
              Label (Label)
              UmbraAbilityName (Label)
            UmbraAbilityText (Label)
            UmbraDescription (Label)
            UmbraSelectButton (Button)
```
</details>

## Level Select

`game/ui/scenes/level_select.tscn` — 82 nodes

![level_select](ui/editor/level_select.png)

<details><summary>Node tree</summary>

```
LevelSelect (Control)
  Background (Control)
  Content (MarginContainer)
    Root (VBoxContainer)
      Top (HBoxContainer)
        Header (HBoxContainer)
          Control (Control)
          VBoxContainer (VBoxContainer)
            ScreenTitle (Label)
            ScreenSubtitle (Label)
        Control (Control)
        BackButton (Button)
      Row (HBoxContainer)
        Card1 (Button)
          VBoxContainer (VBoxContainer)
            Thumb1 (Control)
            Title1 (Label)
            HBoxContainer (HBoxContainer)
              Subtitle1 (Label)
              Control (Control)
              Dot1_1 (Control)
              Dot1_2 (Control)
              Dot1_3 (Control)
              Dot1_4 (Control)
              Dot1_5 (Control)
            Best1 (Label)
        Card2 (Button)
          VBoxContainer (VBoxContainer)
            Thumb2 (Control)
            Title2 (Label)
            HBoxContainer (HBoxContainer)
              Subtitle2 (Label)
              Control (Control)
              Dot2_1 (Control)
              Dot2_2 (Control)
              Dot2_3 (Control)
              Dot2_4 (Control)
              Dot2_5 (Control)
            Best2 (Label)
        Card3 (Button)
          VBoxContainer (VBoxContainer)
            Thumb3 (Control)
            Title3 (Label)
            HBoxContainer (HBoxContainer)
              Subtitle3 (Label)
              Control (Control)
              Dot3_1 (Control)
              Dot3_2 (Control)
              Dot3_3 (Control)
              Dot3_4 (Control)
              Dot3_5 (Control)
            Best3 (Label)
        Card4 (Button)
          VBoxContainer (VBoxContainer)
            Thumb4 (Control)
            Title4 (Label)
            HBoxContainer (HBoxContainer)
              Subtitle4 (Label)
              Control (Control)
              Dot4_1 (Control)
              Dot4_2 (Control)
              Dot4_3 (Control)
              Dot4_4 (Control)
              Dot4_5 (Control)
            Best4 (Label)
      Bottom (HBoxContainer)
        DetailPanel (PanelContainer)
          VBoxContainer (VBoxContainer)
            DetailTitle (Label)
            DetailDesc (Label)
            DetailMeta (Label)
        SidePanel (PanelContainer)
          VBoxContainer (VBoxContainer)
            HBoxContainer (HBoxContainer)
              Label (Label)
              RacerName (Label)
              ChangeButton (Button)
            HBoxContainer2 (HBoxContainer)
              Label (Label)
              Control (Control)
              RivalsOption (OptionButton)
            StartButton (Button)
```
</details>

## Settings

`game/ui/scenes/settings.tscn` — 93 nodes

![settings](ui/editor/settings.png)

<details><summary>Node tree</summary>

```
Settings (Control)
  Background (Control)
  Content (MarginContainer)
    Root (VBoxContainer)
      Top (HBoxContainer)
        Header (HBoxContainer)
          Control (Control)
          VBoxContainer (VBoxContainer)
            Label (Label)
            Label2 (Label)
        Control (Control)
        BackButton (Button)
      Tabs (TabContainer)
        Audio (VBoxContainer)
          HBoxContainer (HBoxContainer)
            Label (Label)
            HBoxContainer (HBoxContainer)
              HSlider (HSlider)
              Label (Label)
          HBoxContainer2 (HBoxContainer)
            Label (Label)
            HBoxContainer (HBoxContainer)
              HSlider (HSlider)
              Label (Label)
          HBoxContainer3 (HBoxContainer)
            Label (Label)
            HBoxContainer (HBoxContainer)
              HSlider (HSlider)
              Label (Label)
        Video (VBoxContainer)
          HBoxContainer (HBoxContainer)
            Label (Label)
            CheckButton (CheckButton)
          HBoxContainer2 (HBoxContainer)
            Label (Label)
            CheckButton (CheckButton)
          HBoxContainer3 (HBoxContainer)
            Label (Label)
            OptionButton (OptionButton)
            Label2 (Label)
          HBoxContainer4 (HBoxContainer)
            Label (Label)
            OptionButton (OptionButton)
          HBoxContainer5 (HBoxContainer)
            Label (Label)
            CheckButton (CheckButton)
        Controls (VBoxContainer)
          Label (Label)
          GridContainer (GridContainer)
            Label (Label)
            Button (Button)
            Label2 (Label)
            Button2 (Button)
            Label3 (Label)
            Button3 (Button)
            Label4 (Label)
            Button4 (Button)
            Label5 (Label)
            Button5 (Button)
            Label6 (Label)
            Button6 (Button)
            Label7 (Label)
            Button7 (Button)
            Label8 (Label)
            Button8 (Button)
          Button (Button)
        Accessibility (VBoxContainer)
          HBoxContainer (HBoxContainer)
            Label (Label)
            HBoxContainer (HBoxContainer)
              HSlider (HSlider)
              Label (Label)
          HBoxContainer2 (HBoxContainer)
            Label (Label)
            CheckButton (CheckButton)
            Label2 (Label)
          HBoxContainer3 (HBoxContainer)
            Label (Label)
            CheckButton (CheckButton)
            Label2 (Label)
          HBoxContainer4 (HBoxContainer)
            Label (Label)
            HBoxContainer (HBoxContainer)
              HSlider (HSlider)
              Label (Label)
        Language (VBoxContainer)
          HBoxContainer (HBoxContainer)
            Label (Label)
            OptionButton (OptionButton)
          Label (Label)
        Credits (VBoxContainer)
          Label (Label)
          RichTextLabel (RichTextLabel)
```
</details>

## Lobby

`game/ui/scenes/lobby.tscn` — 16 nodes

![lobby](ui/editor/lobby.png)

<details><summary>Node tree</summary>

```
Lobby (Control)
  Background (Control)
  Content (MarginContainer)
    Root (VBoxContainer)
      Top (HBoxContainer)
        Header (HBoxContainer)
          Control (Control)
          VBoxContainer (VBoxContainer)
            Label (Label)
            Label2 (Label)
        Control (Control)
        LanTab (Button)
        OnlineTab (Button)
        BackButton (Button)
      StatusLabel (Label)
      Body (VBoxContainer)
```
</details>

## Ai Chat

`game/ui/scenes/ai_chat.tscn` — 34 nodes

![ai_chat](ui/editor/ai_chat.png)

<details><summary>Node tree</summary>

```
AiChat (Control)
  Background (Control)
  Content (MarginContainer)
    Root (VBoxContainer)
      Top (HBoxContainer)
        Avatar (Control)
        VBoxContainer (VBoxContainer)
          Title (Label)
          StatusLabel (Label)
        Control (Control)
        CoachButton (Button)
        HypeButton (Button)
        ChillButton (Button)
        ClearButton (Button)
        BackButton (Button)
      ChatPanel (PanelContainer)
        Scroll (ScrollContainer)
          Messages (VBoxContainer)
            HBoxContainer (HBoxContainer)
              Control (Control)
              MarginContainer (MarginContainer)
                PanelContainer (PanelContainer)
                  RichTextLabel (RichTextLabel)
              Control2 (Control)
      Chips (HFlowContainer)
        Button (Button)
        Button2 (Button)
        Button3 (Button)
        Button4 (Button)
        Button5 (Button)
      InputRow (HBoxContainer)
        InputField (LineEdit)
        SendButton (Button)
  Node (Node)
```
</details>

## Profile

`game/ui/scenes/profile.tscn` — 13 nodes

![profile](ui/editor/profile.png)

<details><summary>Node tree</summary>

```
Profile (Control)
  Background (Control)
  Content (MarginContainer)
    Root (VBoxContainer)
      Top (HBoxContainer)
        Header (HBoxContainer)
          Control (Control)
          VBoxContainer (VBoxContainer)
            Label (Label)
            Label2 (Label)
        Control (Control)
        BackButton (Button)
      Body (VBoxContainer)
```
</details>

## Results

`game/ui/scenes/results.tscn` — 63 nodes

![results](ui/editor/results.png)

<details><summary>Node tree</summary>

```
Results (Control)
  Background (Control)
  Content (MarginContainer)
    Root (VBoxContainer)
      Header (HBoxContainer)
        Control (Control)
        VBoxContainer (VBoxContainer)
          ResultTitle (Label)
          ResultSubtitle (Label)
      Row (HBoxContainer)
        LeftPanel (PanelContainer)
          VBoxContainer (VBoxContainer)
            Grade (Label)
            HBoxContainer (HBoxContainer)
              Label (Label)
              Control (Control)
              TimeValue (Label)
            HBoxContainer2 (HBoxContainer)
              Label (Label)
              Control (Control)
              RingsValue (Label)
            HBoxContainer3 (HBoxContainer)
              Label (Label)
              Control (Control)
              EnemiesValue (Label)
            HBoxContainer4 (HBoxContainer)
              Label (Label)
              Control (Control)
              PlaceValue (Label)
            HSeparator (HSeparator)
            HBoxContainer5 (HBoxContainer)
              Label (Label)
              Control (Control)
              ScoreValue (Label)
        Right (VBoxContainer)
          StandingsPanel (PanelContainer)
            Standings (GridContainer)
              Label (Label)
              Label2 (Label)
              Label3 (Label)
              Label4 (Label)
              Label5 (Label)
              Label6 (Label)
              Label7 (Label)
              Label8 (Label)
              Label9 (Label)
              Label10 (Label)
              Label11 (Label)
              Label12 (Label)
              Label13 (Label)
              Label14 (Label)
              Label15 (Label)
              Label16 (Label)
              Label17 (Label)
              Label18 (Label)
          RewardsPanel (PanelContainer)
            RewardsBox (VBoxContainer)
              Label (Label)
              SubmitLabel (Label)
      Buttons (HBoxContainer)
        ReplayButton (Button)
        NextButton (Button)
        MenuButton (Button)
```
</details>

## Lobby Lan

`game/ui/scenes/views/lobby_lan.tscn` — 23 nodes

![lobby_lan](ui/editor/lobby_lan.png)

<details><summary>Node tree</summary>

```
LobbyLan (HBoxContainer)
  PanelContainer (PanelContainer)
    VBoxContainer (VBoxContainer)
      Label (Label)
      NameEdit (LineEdit)
      HSeparator (HSeparator)
      Label2 (Label)
      LevelOption (OptionButton)
      HostButton (Button)
      HSeparator2 (HSeparator)
      Label3 (Label)
      HBoxContainer (HBoxContainer)
        AddrEdit (LineEdit)
        CodeEdit (LineEdit)
        JoinButton (Button)
  PanelContainer2 (PanelContainer)
    VBoxContainer (VBoxContainer)
      HBoxContainer (HBoxContainer)
        Label (Label)
        Control (Control)
        SearchButton (Button)
      ScrollContainer (ScrollContainer)
        RoomsList (VBoxContainer)
```
</details>

## Lobby Online

`game/ui/scenes/views/lobby_online.tscn` — 24 nodes

![lobby_online](ui/editor/lobby_online.png)

<details><summary>Node tree</summary>

```
LobbyOnline (HBoxContainer)
  PanelContainer (PanelContainer)
    VBoxContainer (VBoxContainer)
      QuickButton (Button)
      HSeparator (HSeparator)
      Label (Label)
      LevelOption (OptionButton)
      HBoxContainer (HBoxContainer)
        SizeOption (OptionButton)
        PrivateCheck (CheckButton)
      CreateButton (Button)
      HSeparator2 (HSeparator)
      Label2 (Label)
      HBoxContainer2 (HBoxContainer)
        CodeEdit (LineEdit)
        JoinButton (Button)
  PanelContainer2 (PanelContainer)
    VBoxContainer (VBoxContainer)
      HBoxContainer (HBoxContainer)
        Label (Label)
        Control (Control)
        RefreshButton (Button)
      ScrollContainer (ScrollContainer)
        RoomsList (VBoxContainer)
```
</details>

## Lobby Signin

`game/ui/scenes/views/lobby_signin.tscn` — 6 nodes

![lobby_signin](ui/editor/lobby_signin.png)

<details><summary>Node tree</summary>

```
LobbySignin (PanelContainer)
  VBoxContainer (VBoxContainer)
    Label (Label)
    Label2 (Label)
    GuestButton (Button)
    SignInButton (Button)
```
</details>

## Profile Auth

`game/ui/scenes/views/profile_auth.tscn` — 39 nodes

![profile_auth](ui/editor/profile_auth.png)

<details><summary>Node tree</summary>

```
ProfileAuth (HBoxContainer)
  PanelContainer (PanelContainer)
    VBoxContainer (VBoxContainer)
      Label (Label)
      UserEdit (LineEdit)
      PasswordEdit (LineEdit)
      StatusLabel (Label)
      HBoxContainer (HBoxContainer)
        LoginButton (Button)
        RegisterButton (Button)
      GuestButton (Button)
      Label2 (Label)
  PanelContainer2 (PanelContainer)
    DeviceBox (VBoxContainer)
      Label (Label)
      HBoxContainer (HBoxContainer)
        Label (Label)
        Control (Control)
        Label2 (Label)
      HBoxContainer2 (HBoxContainer)
        Label (Label)
        Control (Control)
        Label2 (Label)
      HBoxContainer3 (HBoxContainer)
        Label (Label)
        Control (Control)
        Label2 (Label)
      HBoxContainer4 (HBoxContainer)
        Label (Label)
        Control (Control)
        Label2 (Label)
      HBoxContainer5 (HBoxContainer)
        Label (Label)
        Control (Control)
        Label2 (Label)
      HBoxContainer6 (HBoxContainer)
        Label (Label)
        Control (Control)
        Label2 (Label)
```
</details>
