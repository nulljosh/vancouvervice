; Custom event on BP_ThirdPersonPlayerController, wired to IA_SwitchHero (H) the same way IA_EnterCar is wired.
; Each press goes Joshua, Ben, Alexandre and round again. Only the walker's mesh changes, so they stay where they are.
; Ben and Alexandre are tinted stand-ins (unreal/heroes_setup.py, run it first) until there are face scans.
(event Custom|SwitchHero
  (bind walker (Utilities|Casting|CastToCharacter :Object (Actor|GetActorOfClass :ActorClass "/Game/ThirdPerson/Blueprints/BP_ThirdPersonCharacter.BP_ThirdPersonCharacter_C")))
  (bind idx (% (+ (Variables|Default|GetHeroIndex) 1) 3))
  (Variables|Default|SetHeroIndex idx)
  (switch int idx
    (:0 (Components|SkeletalMesh|SetSkeletalMeshAsset (Variables|Character|GetMesh walker) "/Game/Characters/Joshua2/JoshuaHero_m/SkeletalMeshes/JoshuaHero_m.JoshuaHero_m")
        (Development|PrintString "Joshua" :Duration 2.0))
    (:1 (Components|SkeletalMesh|SetSkeletalMeshAsset (Variables|Character|GetMesh walker) "/Game/Characters/Joshua2/StandIns/Hero_Ben.Hero_Ben")
        (Development|PrintString "Ben" :Duration 2.0))
    (:2 (Components|SkeletalMesh|SetSkeletalMeshAsset (Variables|Character|GetMesh walker) "/Game/Characters/Joshua2/StandIns/Hero_Alexandre.Hero_Alexandre")
        (Development|PrintString "Alexandre" :Duration 2.0))))
