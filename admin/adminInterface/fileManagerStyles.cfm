<!--- The File Manager's styles (window 137), shared with the Documents window (139, 2026-12-17) so both look and work the same.
fmRootId is the id of the window's own box and fmWindowName the window's name; the File Manager's when they aren't set. --->
<cfparam name="fmRootId" default="fm">
<cfparam name="fmWindowName" default="fileManagerWindow">
<cfsavecontent variable="fmStyles"><style>
	#fileManagerWindow { padding: 0 !important; }
	#fm { display: flex; flex-direction: column; height: 100%; min-height: 420px; font-size: 14px; }
	#fm .fmBar { display: flex; flex-wrap: wrap; gap: 6px; align-items: center; padding: 8px 10px; border-bottom: 1px solid rgba(128,128,128,.35); }
	#fm .fmBar .k-button { padding: 4px 10px; }
	/* An icon or a file type, then its name: one rule for every such pair (2026-12-16, owner), so the gap never depends on a space in
	   the markup. In a list, the folder's icon is as wide as a file type, so all names start in one column; it stands at the right
	   of that width, next to its name. The gap is about one space (2026-12-17, owner). */
	#fm .fmPair { display: inline-flex; align-items: center; gap: .3em; }
	#fm .fmPair > .fontAwesomeIcon, #fm .fmPair > .fmExt { flex: 0 0 auto; margin: 0; }
	#fm .fmPair > .fmText { min-width: 0; }
	#fm .fmName .fmPair { display: flex; }
	#fm .fmName .fmPair > .fontAwesomeIcon, #fm .fmName .fmPair > .fmExt { box-sizing: border-box; width: 48px; text-align: center; }
	#fm .fmName .fmPair > .fontAwesomeIcon { text-align: right; }
	#fm .fmName .fmPair > .fmExt { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
	#fm .fmBar .fmGap { flex: 1 1 auto; }
	/* The address row (2026-12-16, owner), as in Windows Explorer: back, forward, up, refresh, the path, the search box. */
	#fm:focus { outline: none; }
	#fm .fmNav { position: relative; z-index: 6; display: flex; gap: 4px; align-items: center; padding: 8px 10px; border-bottom: 1px solid rgba(128,128,128,.35); }
	#fm .fmNav .k-button { flex: 0 0 auto; width: 32px; padding: 4px 0; text-align: center; justify-content: center; }
	#fm .fmNav .k-button.fmOff { opacity: .35; cursor: default; }
	#fm .fmNav .fmCrumb { flex: 1 1 auto; min-width: 0; display: flex; align-items: center; overflow: hidden; white-space: nowrap; margin: 0 4px; padding: 0 6px; min-height: 30px; border: 1px solid rgba(128,128,128,.35); border-radius: 4px; font-size: 13px; }
	#fm .fmCrumb a { flex: 0 0 auto; cursor: pointer; text-decoration: none; padding: 3px 6px; border-radius: 3px; }
	#fm .fmCrumb a:last-of-type { flex: 0 1 auto; overflow: hidden; text-overflow: ellipsis; font-weight: 600; }
	#fm .fmCrumb a:hover { background: rgba(128,128,128,.2); }
	#fm .fmCrumb .fmSep { flex: 0 0 auto; opacity: .6; }
	#fm .fmNav input.fmSearch { flex: 0 1 300px; min-width: 200px; height: 32px; box-sizing: border-box; }
	#fm .fmNav .fmFind { display: none; }
	#fm.fmNarrow .fmNav .fmFind { display: inline-block; }
	#fm.fmNarrow .fmNav input.fmSearch { display: none; }
	#fm.fmNarrow.fmSearching .fmNav input.fmSearch { display: block; flex: 1 1 auto; min-width: 0; }
	#fm.fmNarrow.fmSearching .fmNav .fmCrumb { display: none; }
	#fm .fmMore { display: none; position: absolute; top: 100%; min-width: 160px; max-width: 90%; margin: 0; padding: 4px; list-style: none; border: 1px solid rgba(128,128,128,.5); border-radius: 4px; box-shadow: 0 6px 18px rgba(0,0,0,.3); }
	#fm .fmMore li { padding: 6px 10px; border-radius: 3px; cursor: pointer; overflow: hidden; text-overflow: ellipsis; }
	#fm .fmMore li:hover { background: rgba(128,128,128,.25); }
	#fm .fmGroup { display: inline-flex; }
	#fm .fmGroup .k-button { border-radius: 0; }
	#fm .fmGroup .k-button:first-child { border-radius: 4px 0 0 4px; }
	#fm .fmGroup .k-button:last-child { border-radius: 0 4px 4px 0; margin-left: -1px; }
	#fm .fmLevel { padding: 6px 12px; font-size: 13px; border-bottom: 1px solid rgba(128,128,128,.35); display: flex; gap: 10px; align-items: center; flex-wrap: wrap; }
	#fm .fmLevel.fmWhole { background: #c41a10; color: #fff; font-weight: 600; }
	#fm .fmLevel.fmWhole a { color: #fff; }
	#fm #fmSplit { flex: 1 1 auto; min-height: 300px; border: 0; isolation: isolate; }
	#fm .fmPane { overflow: auto; height: 100%; }
	#fm .fmTree ul { list-style: none; margin: 0; padding: 0 0 0 14px; }
	#fm .fmTree > ul { padding: 6px 0; }
	#fm .fmTree li > div { padding: 3px 8px; cursor: pointer; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; border-radius: 3px; }
	#fm .fmTree li > div.k-state-selected { font-weight: 600; }
	#fm .fmTree li > div.fmDropHere { outline: 2px dashed currentColor; }
	#fm .fmTree .fmToggle { display: inline-block; width: 14px; opacity: .7; }
	#fm .fmFolderIcon { color: #e3a21a; }
	#fm .fmTree .fmLocked { opacity: .6; }
	#fm .fmFiles { position: relative; height: 100%; }
	#fm table.fmTable { width: 100%; border-collapse: collapse; }
	#fm table.fmTable th { text-align: left; font-weight: 600; padding: 6px 8px; position: sticky; top: 0; cursor: pointer; white-space: nowrap; }
	#fm table.fmTable td { padding: 5px 8px; border-bottom: 1px solid rgba(128,128,128,.18); white-space: nowrap; }
	#fm table.fmTable td.fmName { white-space: normal; word-break: break-all; }
	#fm table.fmTable tr.fmRow { cursor: default; }
	#fm .fmExt { display: inline-block; min-width: 34px; text-align: center; font-size: 11px; font-weight: 600; border-radius: 3px; padding: 1px 4px; color: #fff; background: #6c757d; }
	#fm .fmExt.code { background: #c41a10; } #fm .fmExt.media { background: #1d6fa8; } #fm .fmExt.refused { background: #555; }
	#fm .fmTiles { display: grid; grid-template-columns: repeat(auto-fill, minmax(120px, 1fr)); gap: 10px; padding: 10px; }
	#fm .fmTile { border: 1px solid rgba(128,128,128,.3); border-radius: 4px; padding: 8px; text-align: center; word-break: break-all; font-size: 12px; cursor: default; }
	#fm .fmTile .fmThumb { height: 70px; display: grid; place-items: center; margin-bottom: 6px; overflow: hidden; }
	#fm .fmTile .fmThumb img { max-width: 100%; max-height: 70px; }
	#fm .fmTile .fmThumb .fontAwesomeIcon { font-size: 34px; opacity: .8; }
	#fm .fmEmpty { padding: 20px; opacity: .75; }
	#fm blockquote { margin: 14px; }
	#fm .fmDrop { display: none; position: absolute; inset: 8px; border: 3px dashed #1d6fa8; border-radius: 8px; background: rgba(29,111,168,.12); z-index: 5; place-items: center; text-align: center; font-size: 18px; font-weight: 600; pointer-events: none; }
	#fm .fmFiles.fmDragging .fmDrop { display: grid; }
	#fm .fmDetails { padding: 12px; font-size: 13px; }
	#fm .fmDetails .fmBig { display: grid; place-items: center; height: 110px; border: 1px solid rgba(128,128,128,.25); border-radius: 4px; margin-bottom: 10px; overflow: hidden; }
	#fm .fmDetails .fmBig img { max-width: 100%; max-height: 110px; }
	#fm .fmDetails .fmBig.fmFontBox { height: auto; min-height: 110px; place-items: stretch; }
	#fm .fmFontSample { padding: 10px 12px; overflow: hidden; word-break: normal; overflow-wrap: anywhere; }
	#fm .fmFontSample > div { margin: 2px 0; }
	#fm .fmFontNote { font-size: 12px; opacity: .75; margin-top: 6px; text-align: center; }
	#fm .fmFontBox:not(:has(.fmFontSample)) { display: flex; flex-direction: column; align-items: center; justify-content: center; }
	#fm .fmTile .fmFontTile { font-size: 34px; line-height: 1; }
	#fm .fmDetails dl { display: grid; grid-template-columns: auto minmax(0,1fr); gap: 4px 10px; margin: 0 0 10px; }
	#fm .fmDetails dt { opacity: .7; } #fm .fmDetails dd { margin: 0; word-break: break-all; }
	#fm .fmDetails .k-button { margin: 3px 4px 3px 0; }
	#fm .fmDetails h5 { margin: 12px 0 6px; font-size: 13px; }
	#fm .fmDetails ul { margin: 0; padding-left: 1.1em; }
	#fm .fmStatus { padding: 6px 12px; border-top: 1px solid rgba(128,128,128,.35); font-size: 13px; min-height: 30px; }
	#fm .fmStatus.fmOk { border-left: 4px solid #37b400; } #fm .fmStatus.fmBad { border-left: 4px solid #c41a10; }
	#fm .fmStatus.fmOk { background: rgba(55,180,0,.14); } #fm .fmStatus.fmBad { background: rgba(196,26,16,.14); }
	#fm .fmStatus.fmBusy { border-left: 4px solid #1d6fa8; background: rgba(29,111,168,.14); }
	#fm .fmStatus.fmBusy::before { content: ""; display: inline-block; width: 11px; height: 11px; margin-right: 8px; vertical-align: -1px; border: 2px solid currentColor; border-right-color: transparent; border-radius: 50%; animation: fmSpin .8s linear infinite; }
	@keyframes fmSpin { to { transform: rotate(360deg); } }
	#fm .fmProgress { height: 4px; background: #1d6fa8; width: 0; transition: width .2s; }
	/* The window's own panels (a code, a zip's preview, settings, backups, the log): over the files, inside the window. */
	#fm .fmModal { display: none; position: absolute; inset: 0; z-index: 20; background: rgba(0,0,0,.35); }
	#fm .fmModal.fmOpen { display: grid; place-items: center; }
	#fm .fmPanel { width: min(760px, 94%); max-height: 88%; overflow: auto; border-radius: 6px; padding: 16px 18px; box-shadow: 0 10px 30px rgba(0,0,0,.35); }
	#fm .fmPanel h4 { margin: 0 0 10px; }
	#fm .fmPanel .fmButtons { display: flex; gap: 8px; flex-wrap: wrap; margin-top: 14px; justify-content: flex-end; }
	#fm .fmPanel table { width: 100%; border-collapse: collapse; font-size: 13px; }
	#fm .fmPanel td, #fm .fmPanel th { padding: 4px 6px; border-bottom: 1px solid rgba(128,128,128,.2); text-align: left; vertical-align: top; }
	#fm .fmPanel .fmNew { color: #2a8a00; font-weight: 600; } #fm .fmPanel .fmReplaces { color: #b26b00; font-weight: 600; } #fm .fmPanel .fmRefused { color: #c41a10; font-weight: 600; }
	#fm .fmPanel label.fmChoice { display: block; padding: 8px 10px; border: 1px solid rgba(128,128,128,.35); border-radius: 4px; margin-bottom: 8px; cursor: pointer; }
	#fm .fmPanel label.fmChoice input { margin-right: 8px; }
	#fm .fmPanel input.fmCode { font-size: 18px; letter-spacing: 3px; width: 10em; }
	#fm .fmWrap { position: relative; flex: 1 1 auto; display: flex; flex-direction: column; min-height: 0; overflow: hidden; }
	@media (max-width: 700px) { #fm .fmBar .fmLabel { display: none; } }
</style></cfsavecontent>
<cfoutput>#replace(reReplace(fmStyles, chr(35) & "fm\b", chr(35) & fmRootId, "all"), "fileManagerWindow", fmWindowName, "all")#</cfoutput>
