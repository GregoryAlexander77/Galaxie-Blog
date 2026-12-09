<cfsilent>
<!--- Note: sync this with the blog.cfc's getPrimaryColorsByTheme function. --->
<cfscript>
	switch (kendoTheme) {
		case "black":
			buttonAccentColor = "db4240";
			accentColor = "0066cc";
			baseColor = "363636";
			headerBgColor = "4D4D4D";
			headerTextColor = "fff";
			hoverBgColor = "3d3d3d";
			hoverBorderColor = "4d4d4d";
			textColor = "ffffff";
			selectedTextColor = "ffffff";
			contentBgColor = "4d4d4d";
			contentBorderColor = "000";
			alternateBgColor = "555";
			error = "db4240";
			warning = "ffc000";
			success = "37b400";
			info = "0066cc";
			titleColor = "8e8e8e";
			break;
		case "blueOpal":
			buttonAccentColor = "0066cc";
			accentColor = "326891";
			// 7bd2f6
			baseColor = "daecf4";
			headerBgColor = "E3EFF7";
			headerTextColor = "000";
			hoverBgColor = "A1D6F7";
			// 13688c
			hoverBorderColor = "3d3d3d";
			textColor = "000";
			selectedTextColor = "fff";
			contentBgColor = "d9ecf5";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "a3d0e4";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "f5f5f5";
			// .k-status{background-color:#f5f5f5}
			error = "db4240";
			warning = "ffb400";
			success = "37b400";
			info = "0066cc";
			titleColor = "8e8e8e";
			break;
		case "bootstrap":
			buttonAccentColor = "428bca";
			accentColor = "428bca";
			baseColor = "ebebeb";
			headerBgColor = "8e8e8e";
			headerTextColor = "333333";
			hoverBgColor = "ebebeb";
			hoverBorderColor = "333333";
			textColor = "333333";
			selectedTextColor = "333333";
			contentBgColor = "ffffff";
			contentBorderColor = "dfdfdf";
			alternateBgColor = "ebebeb";
			error = "d9534f";
			warning = "f0ad4e";
			success = "5cb85c";
			info = "5bc0de";
			titleColor = "8e8e8e";
			break;
		case "default":
			buttonAccentColor = "0066cc";
			accentColor = "f35800";
			baseColor = "fff";
			headerBgColor = "e9e9e9";
			headerTextColor = "000";
			hoverBgColor = "bcb4b0";
			hoverBorderColor = "3d3d3d";
			textColor = "000";
			selectedTextColor = "fff";
			contentBgColor = "fff";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "d5d5d5";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "f5f5f5";
			// .k-status{background-color:#f5f5f5}
			error = "f35800";
			warning = "ffc000";
			success = "37b400";
			info = "0066cc";
			titleColor = "8e8e8e";
			break;
		case "flat":
			buttonAccentColor = "0066cc";
			accentColor = "10c4b2";
			baseColor = "fff";
			headerBgColor = "373940";
			headerTextColor = "fff";
			hoverBgColor = "2eb3a6";
			hoverBorderColor = "3d3d3d";
			textColor = "000";
			selectedTextColor = "fff";
			contentBgColor = "fff";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "fff";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "F5F5F5";
			// .k-status{background-color:#f5f5f5}
			error = "fe633f";
			warning = "feca3f";
			success = "2db245";
			info = "0099cc";
			titleColor = "8e8e8e";
			break;
		case "highContrast":
			buttonAccentColor = "0066cc";
			accentColor = "870074";
			baseColor = "2B232B";
			headerBgColor = "4d4d4d";
			headerTextColor = "fff";
			hoverBgColor = "a7008f";
			hoverBorderColor = "3d3d3d";
			textColor = "ffffff";
			selectedTextColor = "fff";
			contentBgColor = "2c232b";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "674c63";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "1b141a";
			// .k-status{background-color:#f5f5f5}
			error = "e33a13";
			warning = "e9a71d";
			success = "2b893c";
			info = "007da7";
			titleColor = "8e8e8e";
			break;
		case "material":
			buttonAccentColor = "0066cc";
			accentColor = "00b0ff";
			baseColor = "fff";
			headerBgColor = "ebebeb";
			headerTextColor = "000";
			hoverBgColor = "ebebeb";
			hoverBorderColor = "3d3d3d";
			textColor = "000";
			selectedTextColor = "fff";
			contentBgColor = "fff";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "e6e6e6";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "f5f7fa";
			// .k-status{background-color:#f5f5f5}
			error = "f44336";
			warning = "ff9800";
			success = "4caf50";
			info = "2196f3";
			titleColor = "8e8e8e";
			break;
		case "materialBlack":
			buttonAccentColor = "0066cc";
			accentColor = "00b0ff";
			baseColor = "363636";
			headerBgColor = "5A5A5A";
			headerTextColor = "fff";
			hoverBgColor = "606060";
			hoverBorderColor = "3d3d3d";
			textColor = "fff";
			selectedTextColor = "fff";
			contentBgColor = "363636";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "4d4d4d";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "393a3b";
			// .k-status{background-color:#f5f5f5}
			error = "f44336";
			warning = "ff9800";
			success = "4caf50";
			info = "2196f3";
			titleColor = "8e8e8e";
			break;
		case "metro":
			buttonAccentColor = "0066cc";
			accentColor = "7ea700";
			baseColor = "fff";
			headerBgColor = "F5F5F5";
			headerTextColor = "000";
			hoverBgColor = "8ebc00";
			hoverBorderColor = "3d3d3d";
			textColor = "000";
			selectedTextColor = "fff";
			contentBgColor = "fff";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "dbdbdb";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "F5F5F5";
			// .k-status{background-color:#f5f5f5}
			error = "e20000";
			warning = "ffb137";
			success = "2b893c";
			info = "0c779b";
			titleColor = "8e8e8e";
			break;
		case "moonlight":
			buttonAccentColor = "0066cc";
			accentColor = "f4af03";
			baseColor = "424550";
			headerBgColor = "424852";
			headerTextColor = "fff";
			hoverBgColor = "62656F";
			hoverBorderColor = "3d3d3d";
			textColor = "fff";
			selectedTextColor = "000";
			contentBgColor = "424550";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "232d36";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "494C58";
			// .k-status{background-color:#f5f5f5}
			error = "be5138";
			warning = "ea9d07";
			success = "2b893c";
			info = "0c779b";
			titleColor = "8e8e8e";
			break;
		case "nova":
			buttonAccentColor = "0066cc";
			accentColor = "7FD2E3";
			baseColor = "fff";
			headerBgColor = "FAFAFA";
			headerTextColor = "000";
			hoverBgColor = "f5f6f6";
			hoverBorderColor = "FAFAFA";
			textColor = "000";
			selectedTextColor = "000";
			contentBgColor = "fff";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "FAFAFA";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "FAFAFA";
			// .k-status{background-color:#f5f5f5}
			error = "ff2637";
			warning = "ffb82e";
			success = "479b4a";
			info = "1ea2b3";
			titleColor = "8e8e8e";
			break;
		case "office365":
			buttonAccentColor = "0066cc";
			accentColor = "cde6f7";
			baseColor = "fff";
			headerBgColor = "FAFAFA";
			headerTextColor = "000";
			hoverBgColor = "f4f4f4";
			hoverBorderColor = "c9c9c9";
			textColor = "000";
			selectedTextColor = "000";
			contentBgColor = "fff";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "ffff0";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "FAFAFA";
			// .k-status{background-color:#f5f5f5}
			error = "f44336";
			warning = "ffdb04";
			success = "43a047";
			info = "1976d2";
			titleColor = "8e8e8e";
			break;
		case "silver":
			buttonAccentColor = "0066cc";
			accentColor = "1984c8";
			baseColor = "fff";
			headerBgColor = "f3f3f4";
			headerTextColor = "000";
			hoverBgColor = "b6bdca";
			hoverBorderColor = "F6F6F6";
			textColor = "000";
			selectedTextColor = "fff";
			contentBgColor = "f3f3f4";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "dedee0";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "f5f5f5";
			// .k-status{background-color:#f5f5f5}
			error = "d92800";
			warning = "ff9800";
			success = "3ea44e";
			info = "2498bc";
			titleColor = "8e8e8e";
			break;
		case "uniform":
			buttonAccentColor = "0066cc";
			accentColor = "D4D4D4";
			baseColor = "fff";
			headerBgColor = "f5f5f5";
			headerTextColor = "000";
			hoverBgColor = "F6F6F6";
			hoverBorderColor = "F6F6F6";
			textColor = "000";
			selectedTextColor = "000";
			contentBgColor = "fff";
			// td.k-group-cell{background-color:#eae8e8}
			contentBorderColor = "dedee0";
			// k-textbox{border-color:#d5d5d5
			alternateBgColor = "f5f5f5";
			// .k-status{background-color:#f5f5f5}
			error = "d92800";
			warning = "ff9800";
			success = "3ea44e";
			info = "2498bc";
			titleColor = "8e8e8e";
			break;
	}
</cfscript>
</cfsilent>
	
<style>

	/* Allow links to inherit the color. Otherwise the color of the links won't be shown in the selected row. */
	a {color: inherit; }
	
	/* Set the background color */
	.jsgrid-grid-header,
	.jsgrid-grid-body {
		background: "000";
	}

	/* Set the border, background and text for the entire grid. */
	.jsgrid-grid-header,
	.jsgrid-grid-body,
	.jsgrid-header-row > .jsgrid-header-cell,
	.jsgrid-filter-row > .jsgrid-cell,
	.jsgrid-insert-row > .jsgrid-cell,
	.jsgrid-edit-row > .jsgrid-cell {
		border: 1px solid #<cfoutput>#titleColor#</cfoutput>;
		background: #<cfoutput>#baseColor#</cfoutput>;
		color: #<cfoutput>#textColor#</cfoutput>;
	}

	.jsgrid-header-row > .jsgrid-header-cell {
		border-top: 0;
		background: #<cfoutput>#headerBgColor#</cfoutput> !important;
		color: #<cfoutput>#headerTextColor#</cfoutput> !important;
	}

	.jsgrid-header-row > .jsgrid-header-cell,
	.jsgrid-filter-row > .jsgrid-cell,
	.jsgrid-insert-row > .jsgrid-cell {
		background: #<cfoutput>#baseColor#</cfoutput>;
		color: #<cfoutput>#textColor#</cfoutput>;
		border-bottom: 0;
	}

	.jsgrid-header-row > .jsgrid-header-cell:first-child,
	.jsgrid-filter-row > .jsgrid-cell:first-child,
	.jsgrid-insert-row > .jsgrid-cell:first-child {
		border-left: none;
	}

	.jsgrid-header-row > .jsgrid-header-cell:last-child,
	.jsgrid-filter-row > .jsgrid-cell:last-child,
	.jsgrid-insert-row > .jsgrid-cell:last-child {
		border-right: none;
	}

	.jsgrid-header-row .jsgrid-align-right,
	.jsgrid-header-row .jsgrid-align-left {
		text-align: center;
	}

	.jsgrid-grid-header {
		background: #<cfoutput>#headerBgColor#</cfoutput>;
		color: #<cfoutput>#textColor#</cfoutput>;
	}

	.jsgrid-header-scrollbar {
		scrollbar-arrow-color: #f1f1f1;
		scrollbar-base-color: #f1f1f1;
		scrollbar-3dlight-color: #f1f1f1;
		scrollbar-highlight-color: #f1f1f1;
		scrollbar-track-color: #f1f1f1;
		scrollbar-shadow-color: #f1f1f1;
		scrollbar-dark-shadow-color: #f1f1f1;
	}

	.jsgrid-header-scrollbar::-webkit-scrollbar {
		visibility: hidden;
	}

	.jsgrid-header-scrollbar::-webkit-scrollbar-track {
		background: #<cfoutput>#titleColor#</cfoutput>;
	}

	.jsgrid-header-sortable:hover {
		cursor: pointer;
		background: #<cfoutput>#hoverBgColor#</cfoutput>;
	}

	.jsgrid-header-row .jsgrid-header-sort {
		background: #<cfoutput>#hoverBgColor#</cfoutput>;
	}

	.jsgrid-header-sort:before {
		content: " ";
		display: block;
		float: left;
		width: 0;
		height: 0;
		border-style: solid;
	}

	.jsgrid-header-sort-asc:before {
		border-width: 0 5px 5px 5px;
		border-color: transparent transparent #<cfoutput>#headerTextColor#</cfoutput> transparent;
	}

	.jsgrid-header-sort-desc:before {
		border-width: 5px 5px 0 5px;
		border-color: #<cfoutput>#headerTextColor#</cfoutput> transparent transparent transparent;
	}

	.jsgrid-grid-body {
		border-top: none;
		background: #<cfoutput>#baseColor#</cfoutput>;
		color: #<cfoutput>#textColor#</cfoutput>;
		
	}

	.jsgrid-cell {
		border: #<cfoutput>#contentBorderColor#</cfoutput> 1px solid;
	}

	.jsgrid-grid-body .jsgrid-row:first-child .jsgrid-cell,
	.jsgrid-grid-body .jsgrid-alt-row:first-child .jsgrid-cell {
		border-top: none;
	}

	.jsgrid-grid-body .jsgrid-cell:first-child {
		border-left: none;
	}

	.jsgrid-grid-body .jsgrid-cell:last-child {
		border-right: none;
	}

	.jsgrid-row > .jsgrid-cell {
		background: #<cfoutput>#contentBgColor#</cfoutput>;
		color: #<cfoutput>#textColor#</cfoutput>;
	}

	.jsgrid-alt-row > .jsgrid-cell {
		background: #<cfoutput>#alternateBgColor#</cfoutput>;
		color: #<cfoutput>#textColor#</cfoutput>;
	}

	.jsgrid-header-row > .jsgrid-header-cell {
		background: #<cfoutput>#contentBgColor#</cfoutput>;
		color: #<cfoutput>#textColor#</cfoutput>;
	}

	.jsgrid-filter-row > .jsgrid-cell {
		background: #<cfoutput>#baseColor#</cfoutput>;
		color: #<cfoutput>#headerTextColor#</cfoutput>;
		border-bottom: 0;
	}

	.jsgrid-insert-row > .jsgrid-cell {
		background: #e3ffe5;
	}

	.jsgrid-edit-row > .jsgrid-cell {
		background: #<cfoutput>#accentColor#</cfoutput>;
		color: #<cfoutput>#selectedTextColor#</cfoutput>;
	}

	.jsgrid-selected-row > .jsgrid-cell {
		background: #<cfoutput>#hoverBgColor#</cfoutput>; 
		border-color: #<cfoutput>#hoverBorderColor#</cfoutput>;
		/* Change the color of the links */
		/* unvisited link */
		a:link {
		  color: #<cfoutput>#selectedTextColor#</cfoutput>;
		}

		/* visited link */
		a:visited {
		  color: #<cfoutput>#selectedTextColor#</cfoutput>;
		}

		/* mouse over link */
		a:hover {
		  color: #<cfoutput>#selectedTextColor#</cfoutput>;
		}

		/* selected link */
		a:active {
		  color: #<cfoutput>#selectedTextColor#</cfoutput>;
		}
	}
	
	/* Change the color of the update icon */
	.jsgrid .jsgrid-update-button:before {
		color: white;
	}

	.jsgrid-nodata-row > .jsgrid-cell {
		background: #fff;
	}

	.jsgrid-invalid input,
	.jsgrid-invalid select,
	.jsgrid-invalid textarea {
		background: #<cfoutput>#error#</cfoutput>;
		border: 1px solid #<cfoutput>#error#</cfoutput>;
	}
	
	.jsgrid-pager {
		background: #<cfoutput>#baseColor#</cfoutput>;
		color: #<cfoutput>#textColor#</cfoutput>;
		padding-left: 5px;
	}

	.jsgrid-pager-current-page {
		font-weight: bold;
	}

	.jsgrid-pager-nav-inactive-button a {
		color: #d3d3d3;
	}

	.jsgrid-button + .jsgrid-button {
		margin-left: 5px;
	}

	.jsgrid-button:hover {
		opacity: .5;
		transition: opacity 200ms linear;
	}

	.jsgrid .jsgrid-button {
		width: 20px;
		height: 20px;
		font-size: 20px;
		border: none;
		cursor: pointer;
		background-repeat: no-repeat;
		background-color: transparent;
		color: #<cfoutput>#textColor#</cfoutput>;
	}

	@media only screen and (-webkit-min-device-pixel-ratio: 2), only screen and (min-device-pixel-ratio: 2) {
		.jsgrid .jsgrid-button {
			background-size: 24px 352px;
		}
	}

	.jsgrid .jsgrid-mode-button {
		width: 24px;
		height: 24px;
	}

	.jsgrid-mode-on-button {
		opacity: .5;
	}

	.jsgrid-cancel-edit-button { background-position: 0 0; width: 16px; height: 16px; }
	.jsgrid-clear-filter-button { background-position: 0 -40px; width: 16px; height: 16px; }
	.jsgrid-delete-button { background-position: 0 -80px; width: 16px; height: 16px; }
	.jsgrid-edit-button { background-position: 0 -120px; width: 16px; height: 16px; }
	.jsgrid-insert-mode-button { background-position: 0 -160px; width: 24px; height: 24px; }
	.jsgrid-insert-button { background-position: 0 -208px; width: 16px; height: 16px; }
	.jsgrid-search-mode-button { background-position: 0 -248px; width: 24px; height: 24px; }
	.jsgrid-search-button { background-position: 0 -296px; width: 16px; height: 16px; }
	.jsgrid-update-button { background-position: 0 -336px; width: 16px; height: 16px; }

	.jsgrid-load-shader {
		background: #ddd;
		opacity: .5;
		filter: alpha(opacity=50);
	}

	.jsgrid-load-panel {
		width: 15em;
		height: 5em;
		background: #fff;
		border: 1px solid #e9e9e9;
		padding-top: 3em;
		text-align: center;
	}

	.jsgrid-load-panel:before {
		content: ' ';
		position: absolute;
		top: .5em;
		left: 50%;
		margin-left: -1em;
		width: 2em;
		height: 2em;
		border: 2px solid #009a67;
		border-right-color: transparent;
		border-radius: 50%;
		-webkit-animation: indicator 1s linear infinite;
		animation: indicator 1s linear infinite;
	}

	@-webkit-keyframes indicator
	{
		from { -webkit-transform: rotate(0deg); }
		50%  { -webkit-transform: rotate(180deg); }
		to   { -webkit-transform: rotate(360deg); }
	}

	@keyframes indicator
	{
		from { transform: rotate(0deg); }
		50%  { transform: rotate(180deg); }
		to   { transform: rotate(360deg); }
	}

	/* old IE */
	.jsgrid-load-panel {
		padding-top: 1.5em\9;
	}
	.jsgrid-load-panel:before {
		display: none\9;
	}
	
</style>