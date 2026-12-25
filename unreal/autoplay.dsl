; Draft only, not yet applied via apply_missions.py. In-game self-test for the packaged .app:
; launch with -autoplay, it walks the player toward mission one's target (same idea as
; unreal/qa_walk.py's Python driver, but running inside the packaged game instead of the editor),
; logs PASS/FAIL plus a timestamp (qa_app.sh saves it to Saved/Autoplay/result.txt), takes a
; HighResShot, then quits.
;
; Put on BP_ThirdPersonCharacter (has Tick already, and is the actor whose movement we're driving)
; or a small new BP_Autoplay actor placed in the level; either works, comments below assume the
; character. Node names below follow the "Category|Subcategory|Function" style used across the
; other .dsl files in this folder (missions.dsl, heat.dsl, fasttravel.dsl, controller.dsl), which
; all read as the Blueprint node's real category/display name. The ones marked UNCERTAIN below have
; no precedent anywhere in this repo's existing .dsl files, so the exact category path is a
; best guess from the underlying UFUNCTION (UKismetSystemLibrary etc) and should be checked
; against the real node picker in the editor before this gets applied.

; UNCERTAIN: the real node is UKismetSystemLibrary::ParseParam (BlueprintPure, "does the command
; line contain -Param"). Editor search text is usually "Parse Param"; category shown in different
; UE versions has been plain "Utilities" as well as "Utilities|String" like Append here. Confirm
; in the node picker; if wrong, GetCommandLine + a String|Contains check is the fallback.
(event EventBeginPlay
  (bind cmdline (Utilities|GetCommandLine))
  (bind autoplay (Utilities|String|ParseParam :InString cmdline :InParam "autoplay"))
  (if autoplay
    (Variables|Default|SetAutoplayActive true)
    (Variables|Default|SetAutoplayStart (Utilities|Time|GetGameTimeInSeconds))
    (Variables|Default|SetAutoplayStartLoc (Transformation|GetActorLocation :self self))))

; Tick only does anything once EventBeginPlay above set AutoplayActive. Mirrors qa_walk.py:
; steer at the mission-one target every frame, add movement input, stop on arrival or 60 s timeout.
(event EventTick (DeltaSeconds)
  (if (Variables|Default|GetAutoplayActive)
    (bind missions (Actor|GetActorOfClass :ActorClass "/Game/VancouverVice/BP_Missions.BP_Missions_C"))
    ; The app opens on the title screen and missions only count once Started is true, so start a new game the way
    ; missions_graph.dsl does for an empty slot. Its own slot name keeps the pass from saving over Slot1 to Slot3.
    (if (not (Class|BPMissions|GetStarted :self missions))
      (Class|BPMissions|SetSlotName :self missions :SlotName "Autoplay")
      (Class|BPMissions|SetIndex :self missions :Index 0)
      (Class|BPMissions|SetTut :self missions :Tut 0)
      (Class|BPMissions|SetTutPos :self missions :TutPos (Transformation|GetActorLocation :self self))
      (Class|BPMissions|SetTutT :self missions :TutT 0.0)
      (Class|BPMissions|SetStarted :self missions :Started true)
      (Class|BPMissions|SetMenu :self missions :Menu false)
      (Input|EnableInput :self self :PlayerController (Game|GetPlayerController 0)))
    (bind idx (Class|BPMissions|GetIndex :self missions))
    (bind elapsed (- (Utilities|Time|GetGameTimeInSeconds) (Variables|Default|GetAutoplayStart)))
    (if (or (>= idx 1) (> elapsed 60.0))
      (bind passed (>= idx 1))
      (Custom|AutoplayFinish passed elapsed)
      (else
        (bind targets (Class|BPMissions|GetTargets :self missions))
        (bind target (Utilities|Array|Get(acopy) targets 0))
        (bind loc (Transformation|GetActorLocation :self self))
        (bind delta (Math|Vector|Subtract target loc))
        (bind dir (Math|Vector|Normal2D delta))
        (Pawn|AddMovementInput :self self :WorldDirection dir :ScaleValue 1.0)))))

; Logs the result, screenshots, and quits. Runs once (AutoplayActive guards re-entry).
(event Custom|AutoplayFinish (Passed Elapsed)
  (Variables|Default|SetAutoplayActive false)
  (bind stamp (Utilities|Time|Now))
  (bind status (select Passed "PASS" "FAIL"))
  (bind line (Utilities|String|Append status (Utilities|String|Append " " (Utilities|String|Append (Utilities|Text|ToString stamp) (Utilities|String|Append " elapsed=" (Utilities|Conversions|FloatToString Elapsed))))))
  ; A packaged game has no built-in "write text file" node, so print the result to the app's log.
  ; unreal/qa_app.sh finds the AUTOPLAY line there and writes Saved/Autoplay/result.txt from it.
  ; Print String reaches the log in Development builds (what package.sh makes), not in Shipping.
  (Development|PrintString (Utilities|String|Append "AUTOPLAY " line) :Duration 0.0)
  ; ExecuteConsoleCommand and QuitGame are written as in missions_graph.dsl.
  (Development|ExecuteConsoleCommand :Command "HighResShot 1920x1080")
  (Utilities|FlowControl|Delay :Duration 1.0)  ; let the screenshot finish writing before quitting
  (Game|QuitGame :SpecificPlayer (Game|GetPlayerController 0)))
