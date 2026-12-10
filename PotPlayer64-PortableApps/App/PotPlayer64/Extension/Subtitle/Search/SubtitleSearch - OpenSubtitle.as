/*
	subtitle search by opensubtitle
*/

// void OnInitialize()
// void OnFinalize()
// string GetTitle() 																-> get title for UI
// string GetVersion																-> get version for manage
// string GetDesc()																	-> get detail information
// string GetLoginTitle()															-> get title for login dialog
// string GetLoginDesc()															-> get desc for login dialog
// string GetUserText()																-> get user text for login dialog
// string GetPasswordText()															-> get password text for login dialog
// string ServerCheck(string User, string Pass) 									-> server check
// string ServerLogin(string User, string Pass) 									-> login
// void ServerLogout() 																-> logout
// string GetWebAccountUrl()							-> login process by WebBrowser
// string GetWebAccountDomain()							-> transport cookie domain for login
//------------------------------------------------------------------------------------------------
// string GetLanguages()															-> get support language
// string SubtitleWebSearch(string MovieFileName, dictionary MovieMetaData)			-> search subtitle bu web browser
// array<dictionary> SubtitleSearch(string MovieFileName, dictionary MovieMetaData)	-> search subtitle
// string SubtitleDownload(string id)												-> download subtitle
// string GetUploadFormat()															-> upload format
// string SubtitleUpload(string MovieFileName, dictionary MovieMetaData, string SubtitleName, string SubtitleContent)	-> upload subtitle
 
uint64 GetHash(string FileName, int64 &out size)
{
	uint64 hash = 0;
	uintptr fp = HostFileOpen(FileName);
	
	size = 0;
	if (fp != 0)
	{
		size = HostFileLength(fp);
		hash = size;
		
		for (int i = 0; i < 65536 / 8; i++) hash = hash + HostFileReadQWORD(fp);
		
		int64 ep = size - 65536;
		if (ep < 0) ep = 0;

		HostFileSeek(fp, ep, 0);
		for (int i = 0; i < 65536 / 8; i++) hash = hash + HostFileReadQWORD(fp);

		HostFileClose(fp);
	}
	
	return hash;
}

string Token = "";
bool AnonymousSession = false;
string ISDB_URL = "https://www.opensubtitles.org/isdb/";
string RPC_URL = "https://api.opensubtitles.org/xml-rpc";

bool CallWithToken(string method, XmlRpcValue args, XmlRpcValue &out res)
{
	XmlRpcClient xmlrpc(RPC_URL);
	for (int attempt = 0; attempt < 2; attempt++)
	{
		if (Token.empty()) ServerLogin("", "");
		if (Token.empty()) return false;

		args[0] = Token;
		if (!xmlrpc.execute(method, args, res) || !res.isObject()) return false;

		XmlRpcValue status = res["status"];
		if (!status.isString() || status.asString().find("200") == 0) return true;
		if (!AnonymousSession || status.asString().find("401") != 0) return false;

		Token = "";
	}
	return false;
}

array<dictionary> SubtitleSearch(string MovieFileName, dictionary MovieMetaData)
{
	array<dictionary> ret;
	int64 size = 0;
	uint64 hash = GetHash(MovieFileName, size);
	string query = string(MovieMetaData["fileName"]);
	if (!query.empty())
	{
		string extension = string(MovieMetaData["fileExtension"]);
		if (!extension.empty()) query += "." + extension;
	}
	else query = string(MovieMetaData["title"]);

	XmlRpcValue args, res;
	int queryIndex = 0;
	if (hash > 0 && size > 0)
	{
		args[1][queryIndex]["sublanguageid"] = "all";
		args[1][queryIndex]["moviehash"] = formatUInt(hash, "0h", 16);
		args[1][queryIndex]["moviebytesize"] = formatInt(size);
		queryIndex++;
	}
	if (!query.empty())
	{
		args[1][queryIndex]["sublanguageid"] = "all";
		args[1][queryIndex]["query"] = query;
		queryIndex++;
	}
	if (queryIndex == 0) return ret;

	args[2]["limit"] = 500;
	if (CallWithToken("SearchSubtitles", args, res))
	{
		dictionary seen;
		XmlRpcValue data = res["data"];

		if (data.isArray())
		{
			for(int i = 0, len = data.size(); i < len; i++)
			{
				XmlRpcValue v = data[i];
				
				if (v.isObject())
				{
					XmlRpcValue MovieName = v["MovieName"];
					XmlRpcValue IDSubtitleFile = v["IDSubtitleFile"];
				
					if (MovieName.canString() && IDSubtitleFile.canString())
					{
						string id = IDSubtitleFile.asString();
						if (id.empty() || seen.exists(id)) continue;
						seen[id] = true;

						dictionary item;
						XmlRpcValue matchedBy = v["MatchedBy"];
						if (matchedBy.isString() && matchedBy.asString() == "moviehash") item["exactMatch"] = "true";

						XmlRpcValue MovieYear = v["MovieYear"];
						if (MovieYear.canString()) item["year"] = MovieYear.asString();
					
						item["id"] = id;
						item["title"] = MovieName.asString();
					
						XmlRpcValue SubFileName = v["SubFileName"];
						if (SubFileName.canString()) item["fileName"] = SubFileName.asString();
					
						XmlRpcValue SubFormat = v["SubFormat"];
						if (SubFormat.isString()) item["format"] = SubFormat.asString();
					
						XmlRpcValue LanguageName = v["LanguageName"];
						if (LanguageName.isString()) item["language"] = LanguageName.asString();
					
						XmlRpcValue ISO639 = v["ISO639"];
						if (ISO639.isString()) item["lang"] = ISO639.asString();
					
						XmlRpcValue SubSumCD = v["SubSumCD"];
						XmlRpcValue SubActualCD = v["SubActualCD"];
						if (SubSumCD.canString() && SubActualCD.canString()) item["disc"] = SubActualCD.asString() + "/" + SubSumCD.asString();
					
						XmlRpcValue SubDownloadsCnt = v["SubDownloadsCnt"];
						if (SubDownloadsCnt.canString()) item["downloadCount"] = SubDownloadsCnt.asString();
					
						XmlRpcValue SeriesSeason = v["SeriesSeason"];
						if (SeriesSeason.canString()) item["seasonNumber"] = SeriesSeason.asString();
					
						XmlRpcValue SeriesEpisode = v["SeriesEpisode"];
						if (SeriesEpisode.canString()) item["episodeNumber"] = SeriesEpisode.asString();
					
						XmlRpcValue SubtitlesLink = v["SubtitlesLink"];
						if (SubtitlesLink.canString()) item["url"] = SubtitlesLink.asString();
					
						XmlRpcValue IDMovieImdb = v["IDMovieImdb"];
						if (IDMovieImdb.canString()) item["imdb"] = IDMovieImdb.asString();
					
						XmlRpcValue SubBad = v["SubBad"];
						if (SubBad.canString()) item["isBad"] = SubBad.asString();
					
						XmlRpcValue SubHearingImpaired = v["SubHearingImpaired"];
						if (SubHearingImpaired.canString()) item["hearingImpaired"] = SubHearingImpaired.asString();
						
						ret.insertLast(item);
						
					}
				}
			}
		}
	}
	
	return ret;
}

string SubtitleDownload(string id)
{
	if (id.empty()) return "";

	XmlRpcValue args, res;
	args[1][0] = id;
	if (CallWithToken("DownloadSubtitles", args, res))
	{
		XmlRpcValue data = res["data"];

		if (data.isArray() && data.size() > 0)
		{
			XmlRpcValue sub = data[0];		
			
			if (sub.isObject())
			{
				XmlRpcValue bsse64 = sub["data"];
				
				if (bsse64.isString()) return HostBase64Dec(bsse64.asString());
			}
		}
	}
	return "";
}

string GetTitle()
{
	return "OpenSubtitles";
}

string GetVersion()
{
	return "1";
}

string GetDesc()
{
	return "https://api.opensubtitles.org";
}

string GetLanguages()
{
	string ret = "";
	XmlRpcClient xmlrpc(RPC_URL);
	XmlRpcValue args, res;	
	
	args = "en";
    if (xmlrpc.execute("GetSubLanguages", args, res) && res.isObject())
	{
		XmlRpcValue data = res["data"];
		
		if (data.isArray())
		{
			for(int i = 0, len = data.size(); i < len; i++)
			{
				XmlRpcValue lang = data[i];
				
				if (lang.isObject())
				{
					//XmlRpcValue SubLanguageID = lang["SubLanguageID"];
					XmlRpcValue ISO639 = lang["ISO639"];
					
					if (ISO639.canString())
					{
						string iso = ISO639.asString();
						
						if (!iso.empty())
						{
							if (ret.empty()) ret = iso;
							else ret = ret + "," + iso;
						}
					}
				}
			}
		}
	}
	return ret;
}

string GetLoginTitle()
{
	return "";
}

string GetLoginDesc()
{
	return "";;
}

string ServerCheck(string User, string Pass)
{
	return ServerLogin(User, Pass);
}

string ServerLogin(string User, string Pass)
{
	string ret = "";
	XmlRpcClient xmlrpc(RPC_URL);
	XmlRpcValue args, res;
	
	args[0] = User;
	args[1] = Pass;
	args[2] = "en";
	args[3] = "VLsub 0.10.2";
	if (xmlrpc.execute("LogIn", args, res) && res.isObject())
	{
		XmlRpcValue token = res["token"];
		XmlRpcValue status = res["status"];
		
		if (token.canString())
		{
			ServerLogout();
			Token = token.asString();
			AnonymousSession = User.empty();
		}
		if (status.canString()) return status.asString();
	}
	return "cannot connect";
}

void ServerLogout()
{
	if (!Token.empty())
	{
		XmlRpcClient xmlrpc(RPC_URL);
		XmlRpcValue args, res;
		
		args[0] = Token;
		xmlrpc.execute("LogOut", args, res);
		Token = "";
	}
	AnonymousSession = false;
}

string SubtitleWebSearch(string MovieFileName, dictionary MovieMetaData)
{
	string url = ISDB_URL + "index.php?";
	int64 size = 0;
	uint64 hash = GetHash(MovieFileName, size);
	string title = string(MovieMetaData["title"]);
	string param = "name[0]=" + HostUrlEncode(title) + "&hash[0]=" + formatUInt(hash, "0h", 16) + "&size[0]=" + formatUInt(size, "0h", 16);
	
	return url + param;
}

string GetUploadFormat()
{
	return "srt";
}


string SubtitleUpload(string MovieFileName, dictionary MovieMetaData, string SubtitleName, string SubtitleContent)
{
	if (!Token.empty() && !AnonymousSession)
	{
		int64 size = 0;
		uint64 hash = GetHash(MovieFileName, size);
		string MovieName = string(MovieMetaData["title"]);
		XmlRpcClient xmlrpc(RPC_URL);
		XmlRpcValue args, result;
		string hashStr = formatUInt(hash, "0h", 16);
		
		args[0] = Token;
		args[1]["cd1"]["moviehash"] = hashStr;
		args[1]["cd1"]["moviebytesize"] = formatUInt(size);
		args[1]["cd1"]["subhash"] = HostHashMD5(SubtitleContent);
		args[1]["cd1"]["subfilename"] = SubtitleName;
		args[1]["cd1"]["moviefilename"] = MovieName;	
		if (xmlrpc.execute("TryUploadSubtitles", args, result) && result.isObject())
		{
			XmlRpcValue alreadyindb = result["alreadyindb"];
			
			if (alreadyindb.isBool() && alreadyindb.asBool()) return "already exist";
			else if (alreadyindb.isInt() && alreadyindb.asInt() != 0) return "already exist";
			else
			{
				string imdb = "";
				XmlRpcValue data = result["data"];
				
				if (data.isArray())
				{
					XmlRpcValue data0 = data[0];
					
					if (data0.isObject())
					{
						XmlRpcValue IDMovieImdb = data0["IDMovieImdb"];
						
						if (IDMovieImdb.canString()) imdb = IDMovieImdb.asString();
					}
				}
				
				if (imdb.empty()) // get imdb by CheckMovieHash
				{
					XmlRpcValue _args, _result;
					
					_args[0] = Token;
					_args[1][0] = hashStr;
					if (xmlrpc.execute("CheckMovieHash", _args, _result) && _result.isObject())
					{
						XmlRpcValue data2 = _result["data"];
						
						if (data2.isObject())
						{
							XmlRpcValue moviehash = data2[hashStr];
							
							if (moviehash.isObject())
							{							
								XmlRpcValue ServerName = moviehash["MovieName"];
								
								if (ServerName.isString())
								{
									if (HostCompareMovieName(MovieName, ServerName.asString()))
									{
										XmlRpcValue IDMovieImdb = moviehash["IDMovieImdb"];
										
										if (IDMovieImdb.canString()) imdb = IDMovieImdb.asString();
									}
								}
							}
						}
					}
				}

				if (imdb.empty()) // get imdb by CheckMovieHash2
				{
					XmlRpcValue _args, _result;
					
					_args[0] = Token;
					_args[1][0] = hashStr;
					if (xmlrpc.execute("CheckMovieHash2", _args, _result) && _result.isObject())
					{
						XmlRpcValue data2 = _result["data"];
						
						if (data2.isObject())
						{
							XmlRpcValue moviehash = data2[hashStr];
							
							if (moviehash.isArray())
							{
								for(int i = 0, len = moviehash.size(); i < len; i++)
								{
									XmlRpcValue v = moviehash[i];
									
									if (v.isObject())
									{
										XmlRpcValue ServerName = v["MovieName"];
										
										if (ServerName.isString())
										{
											if (HostCompareMovieName(MovieName, ServerName.asString()))
											{
												XmlRpcValue IDMovieImdb = moviehash["IDMovieImdb"];
												
												if (IDMovieImdb.canString())
												{
													imdb = IDMovieImdb.asString();
													break;
												}
											}
										}
									}
								}
							}
						}
					}
				}

				if (imdb.empty()) // get imdb by SearchMoviesOnIMDB
				{
					XmlRpcValue _args, _result;

					_args[0] = Token;
					_args[1] = MovieName;
					if (xmlrpc.execute("SearchMoviesOnIMDB", _args, _result) && _result.isObject())
					{
						XmlRpcValue data2 = _result["data"];
						
						if (data2.isArray())
						{
							for(int i = 0, len = data2.size(); i < len; i++)
							{
								XmlRpcValue v = data2[i];
								
								if (v.isObject())
								{						
									XmlRpcValue title = v["title"];
									
									if (title.isString())
									{
										if (HostCompareMovieName(MovieName, title.asString()))
										{
											XmlRpcValue id = v["id"];
											
											if (id.canString())
											{
												imdb = id.asString();
												break;
											}
										}
									}
								}
							}
						}
					}
				}
				
				if (!imdb.empty()) // if imdb is exist
				{
					XmlRpcValue _args, _result;
				
					_args[0] = Token;
					_args[1][0]["moviehash"] = hashStr;
					_args[1][0]["moviebytesize"] = size;
					_args[1][0]["imdbid"] = imdb;
					_args[1][0]["subfilename"] = SubtitleName;
					_args[1][0]["moviefilename"] = MovieName;
					if (xmlrpc.execute("InsertMovieHash", _args, _result) && _result.isObject())
					{
						string gzip = HostBase64Enc(HostGzipCompress(SubtitleContent));
						
						args[1]["cd1"]["subcontent"] = gzip;
						args[1]["baseinfo"]["idmovieimdb"] = imdb;
						if (xmlrpc.execute("UploadSubtitles", args, result) && result.isObject())
						{
							XmlRpcValue status = result["status"];

							if (status.isString()) return status.asString();
							return "upload subtitle fail";
						}
						return "upload subtitle error";
					}
					return "insert movie hash error";
				}
				return "cannot find imdb";
			}
			// return "try upload fail";
		}
		return "try upload error";
	}
	return "not login";
}

