%global query;
%global src_id;
%global srcentitytype;
%global query_start;
%global query_limit;
%put &query;
%put &src_id;

options minoperator;
%macro querytest;
	%put inside;
	%put &=query;
	filename myquery temp;
	filename lnkquery temp;
	filename cntresp temp;

    %let base_url = %sysfunc(getoption(servicesbaseurl));
    %put &=base_url;
    
    /* Get all the relationship links and number of current links */
	proc http
		url="&BASE_URL./svi-datahub/links/count?entityTypeName=&srcentitytype%str(&)entityId=&src_id"
		oauth_bearer=sas_services
		method="GET"
		out=cntresp;
		headers
			"Accept"="application/json"
			"Accept"="application/vnd.sas.collection+json"
            "Accept"="application/vnd.sas.error"
			"Accept-Item"="application/vnd.sas.investigation.link.count"
			"Content-Type"="application/json";
	run;
	
	libname ctmp JSON fileref=cntresp;
    /* For debugging, show me what came back */
    title Count results;
	proc print data=ctmp.items; run;
	proc contents data=ctmp._all_; run;

    
    /* Capture the relationship links and respective counts */
    proc sql;
        select count(*), toEntityTypeName, quote(trim(toEntityTypeName),'"'), linkCount into :entcnt, :toent separated by ' ', :types_lst separated by ',', :lnkcnt separated by ' '
        from ctmp.items
        where toEntityTypeName is not null;
    quit;
    %put &=toent;
    %put &=lnkcnt;
    %put &=entcnt;
    %put &=types_lst;

	filename lnkresp temp;
	
    /* Loop through all the relationship links and see what specific entity IDs link already */
    %let tot_links=1;
    %let linked_objs="&src_id"; /* Initialize with dummy data */
    %do i=1 %to &entcnt;
        %let entname=%scan(&toent, &i, ' ');
        %put &=entname;
        filename lrh temp;
        proc http
            url="&base_url./svi-datahub/links?_fromEntityTypeName=&srcentitytype%str(&)_entityTypeName=&srcentitytype%str(&)_entityId=&src_id%str(&)_relationshipName=&entname"
            oauth_bearer=sas_services
            method="GET"
            out=lnkresp
            headerout=lrh;
            headers
                "Accept"="application/json"
                "Accept"="application/vnd.sas.collection"
                "Accept-Item"="application/json"
                "Content-Type"="application/json";
        run;
	
        libname ltmp JSON fileref=lnkresp;
        
        proc sql;
            select count into :lnk_cnt
            from ltmp.root;
        quit;
        %put &=lnk_cnt;
        %if &lnk_cnt > 0 %then %do;
            %let tot_links=%eval(&tot_links+&lnk_cnt);
            proc sql;
                select count(*), quote(trim(toObjectId),'"'), quote(trim(fromObjectId),'"') into :obj_cnt, :to_linked_objs separated by " ", :from_linked_objs separated by " "
                from ltmp.items;
            quit;
            %do j=1 %to &obj_cnt;
                %let to_obj = %scan(&to_linked_objs,&j,' ');
                %let from_obj = %scan(&from_linked_objs,&j,' ');
                %if not (&to_obj in &linked_objs) %then %let linked_objs=&linked_objs &to_obj;
                %if not (&from_obj in &linked_objs) %then %let linked_objs=&linked_objs &from_obj;
            %end;
            /*
            %let linked_objs=&linked_objs &to_linked_objs &from_linked_objs;
            */
            %put &=linked_objs;
        %end;
        
        /* For debugging, show me the response to the links query */
        data _null_;
            infile lnkresp _infile_=line;
            input;
            list;
        run;

        /* For debugging, show me the results of the current links */
        title Current links;
        proc print data=ltmp.root; run;
        proc print data=ltmp.items; run;
        proc contents data=ltmp._all_; run;
        libname ltmp clear;	

    %end;
    %put &=linked_objs;

    /* Build the query string, restricted to types for which there is a defined relationship link */
    /* Remove originating object from search results */
    %let query=&query -_label:&src_id;
	data _null_;
		file myquery;
		/*
		put %unquote(%str(%'{"query":{"type": "text","language":"lucene","text":"&query"},"visualizations":{"1":{"type":"hits"},"2":{"type":"summary","start":1,"limit":5}}}%'));
		*/
		put %unquote(%str(%'{"types":[&types_lst],"query":{"type": "text","language":"lucene","text":"&query"},"visualizations":{"1":{"type":"hits"},"2":{"type":"summary","start":&query_start.,"limit":&query_limit.}}}%'));
    run;

    /* For debugging, show me the constructed query */
	data _null_;
		infile myquery _infile_=line;
		input;
		list;
    run;

    /* Run the query */
	filename qresp temp;
		proc http
		url="&base_url./svi-sand/searches/"
		oauth_bearer=sas_services
		in=myquery
		method="POST"
		out=qresp;
		headers
			"Accept"="application/json"
			"Accept"="application/vnd.sas.sand.search.response+json"
			"Accept"="application/vnd.sas.error+json"
			"Content-Type"="application/json";
	run;

    /* For debugging, show me the query results */
	%put here;
	data _null_;
		infile qresp _infile_=line;
		input;
		list;
	run;
	
	libname rtmp JSON fileref=qresp;
    /* For debugging, show me the query results */
    title Query results;
	proc contents data=rtmp._all_; run;

    proc sql;
        select hitCount into :hit_cnt from rtmp.visualizations_2;
    quit;
    %let hit_cnt=%sysfunc(strip(&hit_cnt));

    /* Create the table of results if we got some hits */
    %if &hit_cnt > 0 %then %do;

        /* For debugging, show me the query results */
        proc print data=rtmp.__results; run;
        proc print data=rtmp.results_fields; run;
        
        data all_results;
            merge rtmp.__results(in=a) rtmp.results_fields(in=b rename=(type=fieldType));
            by ordinal_results;
            if a and b;
        run;
        /* For debugging, show me the merged results */
        proc print data=all_results; run;
        
        /* Create the HTML query output */
        data _null_;
            file _webout;
            put '<html>';
            put '<head>';
            /*put '<link rel="stylesheet" href="/SASJobExecution/?_file=/Public/JE/QueryStyle.css">';*/
            put %unquote(%str(%'<link rel="stylesheet" href="/SASJobExecution/?_file=&je_cont_location./QueryStyle.css">%'));
            put '</head>';
            put '<body>';
            /*put '<script type="text/javascript" src="/SASJobExecution/?_file=/Public/JE/QueryCode.js" defer></script>';*/
            put %unquote(%str(%'<script type="text/javascript" src="/SASJobExecution/?_file=&je_cont_location./QueryCode.js" defer></script>%'));
            put %unquote(%str(%'<h1>Search Results (&hit_cnt)</h1>%'));
            put '<form id="cbform" action="/SASJobExecution/">';
            /*put '<input	type="hidden" name="_program" value="/Public/JE/QueryTest_pt2" />';*/
            put %unquote(%str(%'<input	type="hidden" name="_program" value="&je_cont_location./QueryTest_pt2" />%'));
            put '<input	type="hidden" name="_action" value="wait" />';
            put %unquote(%str(%'<input type="hidden" name="src_id" value="&src_id" />%'));
            put %unquote(%str(%'<input type="hidden" name="srcentitytype" value="&srcentitytype" />%'));
            put %unquote(%str(%'<input type="hidden" name="query" value="&query" />%'));
            put %unquote(%str(%'<input type="hidden" name="query_start" value="&query_start" />%'));
            put %unquote(%str(%'<input type="hidden" name="query_limit" value="&query_limit" />%'));
            put %unquote(%str(%'<input type="hidden" name="je_cont_location" value="&je_cont_location" />%'));
            put '<table><tr><td><table>';
        run;
        data _null_;
            file _webout;
            set all_results;
            by ordinal_results;
            last_ord=lag(ordinal_results);
            /* */
            length row_class $25 disabled $8 total_lnk 8 base_url $100;
            row_class='unlinked';
            disabled=' ';
            total_lnk=&tot_links;
            base_url="&base_url";
            if total_lnk > 0 then do;
                if id in (&linked_objs.) then do;
                    row_class='linked';
                    disabled='disabled';
                end;
            end;
            /* */
            if first.ordinal_results then do;
                put '</table></td></tr></table><table>';
                put '<tr class="'row_class+(-1)'">';
                put '<td width="100px" align="center"><input type="checkbox" class="form-checkbox" id="cb_' ordinal_results+(-1) '" name="cb_' ordinal_results+(-1) '" value="' type +(-1) '+' id+(-1) '" ' disabled+(-1) '></td>';
                put '<td><table>';
                put '<tr><th align="left" width="250px">' typeLabel+(-1) '</th><td>';
                put '<a href="' base_url+(-1) '/SASVisualInvestigator/index.html?continue#/document/' type+(-1) '/' id+(-1) '" target="_blank">';
                put Label+(-1);
                put '</a></td></tr>';
                /*put '<tr><th></th><td></td></tr>';*/
            end;
            put '<tr><td align="left" valign="top">' name+(-1) ':</td><td>' value+(-1) '</td></tr>';
            if last.ordinal_results then do;
                put '</table></td><td><table><td>';
                put row_class;
                put '</td>';
            end;
        run;
        data _null_;
            file _webout;
            length prev_disabled $8 next_disabled $8;
            put '</table></td></tr></table><hr>';
            put '<button type="submit" id="linkSub" disabled>Submit link request</button>';
            put '</form>';

            %let prev_start=%eval(&query_start - &query_limit);
            %if %eval(&prev_start > 0) %then %do;
                prev_disabled=' ';
            %end;
            %else %do;
                prev_disabled='disabled';
            %end;
            put '<form id="prev" action="/SASJobExecution/">';
            /*put '<input	type="hidden" name="_program" value="/Public/JE/QueryTest" />';*/
            put %unquote(%str(%'<input	type="hidden" name="_program" value="&je_cont_location./QueryTest" />%'));
            put '<input	type="hidden" name="_action" value="wait" />';
            put %unquote(%str(%'<input type="hidden" name="src_id" value="&src_id" />%'));
            put %unquote(%str(%'<input type="hidden" name="query" value="&query" />%'));
            put %unquote(%str(%'<input type="hidden" name="query_start" value="&prev_start" />%'));
            put '<button type="submit" ' prev_disabled+(-1) '>';
            put %unquote(%str(%'Previous &query_limit results%'));
            put '</button>';
            put '</form>';

            %let next_start=%eval(&query_start + &query_limit);
            %if %eval(&next_start <= &hit_cnt) %then %do;
                next_disabled=' ';
            %end;
            %else %do;
                next_disabled='disabled';
            %end;
            put '<form id="next" action="/SASJobExecution/">';
            /*put '<input	type="hidden" name="_program" value="/Public/JE/QueryTest" />';*/
            put %unquote(%str(%'<input	type="hidden" name="_program" value="&je_cont_location./QueryTest" />%'));
            put '<input	type="hidden" name="_action" value="wait" />';
            put %unquote(%str(%'<input type="hidden" name="src_id" value="&src_id" />%'));
            put %unquote(%str(%'<input type="hidden" name="query" value="&query" />%'));
            put %unquote(%str(%'<input type="hidden" name="query_start" value="&next_start" />%'));
            put '<button type="submit" ' next_disabled+(-1) '>';
            put %unquote(%str(%'Next &query_limit results%'));
            put '</button>';
            put '</form>';
            put '</body>';
            put '</html>';
        run;
    %end;
    %else %do;
        data _null_;
            file _webout;
            put '<html>';
            put '<body>';
            put '<h1>No results found! Enter a different search query...</h1>';
            put '</html>';
            put '</body>';
        run;
    %end;
        
	/* Debugging */
	
	data _null_;
		infile cntresp _infile_=line;
		input;
		list;
	run;	

	data _null_;
		infile qresp _infile_=line;
		input;
		list;
	run;
	
	data _null_;
		infile lnkresp _infile_=line;
		input;
		list;
	run;	

	data _null_;
		infile lrh _infile_=line;
		input;
		list;
	run;
	
	/*ods html close;*/
%mend querytest;



%querytest;