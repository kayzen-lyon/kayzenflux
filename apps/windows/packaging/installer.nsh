; Mise à jour lancée par l'application (--updated) : aucune page, puis relance si --force-run.
!macro customInit
  ${if} ${isUpdated}
    SetSilent silent
  ${endif}
!macroend
