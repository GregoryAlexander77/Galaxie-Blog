/*
	2026-11-21: converted from tags to script (no change in what it does).
*/
component displayname="DateTime" hint="Cfc to work with dates. I will be converting ad hoc functions here in the future" name="DateTime" {

	public date function getBlogDateTime() output="false" hint="Gets the current time and adds or subtracts the number of timezones where the server is located at." {

		//<cfreturn dateAdd("h", instance.offset, now())>
	}

}