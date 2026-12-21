# sas-vi-bulk-relateJE
This repository provides Job Execution code that can be used to relate entities in bulk to a target entity. This was driven by a use case to easily relate multiple objects to a reporting entity for dissemination. This can therefore be paired with a print/document template to create consistent reports summarizing entities related to a particular avenue of research or investigation.

This Job Execution can be deployed by importing the files to the SAS Content folder.

1. Download the .json, .css and .js files to your workstation.
2. In SAS Environment Manager, click the "Import" option in the left navigation bar.
3. Click "Choose file to import".
4. Navigate to the location of the .json files, select BulkRelate.json and click "Open".
5. Note the default location is in /Public/JE.
6. Click "Import Now".
7. Repeat these steps for BulkRelated2.json.
8. In SAS Environment Manager, click the "Content" option in the left navigation bar.
9. Upload the .css and .js files to the same location as the Job Execution code (default: /Public/JE).
10. In the SAS Job Execution application, adjust the job execution parameters. Right click on the BulkRelate job execution and select "Properties".
11. Select the "Parameters" option.
12. Verify the correct "_contextName" is selected for your environment.
13. For "srcentitytype", select the report entity that you will be relating all other entities to.
14. You can set a value for query_limit, as desired.
15. Verify the je_cont_location matches the location where you deployed the Job Execution code to (default: /Public/JE).

To use this Job Execution in SAS Visual Investigator:
1. On your entity page, add an IFrame control object.
2. For the URL, follow this example:

   a. https://sasserver.demo.sas.com/SASJobExecution/?_program=/Public/JE/BulkRelate
   
   b. Ensure that the base URL is correct (e.g. sasserver.demo.sas.com
   
   c. Ensure the program location is correct (default: /Public/JE)

This Job Execution will allow users to enter queries to find entities that can be related to the reporting entity. Ensure that these relationships are set up. Query results will provide a list of relatable entities, allowing selections of unrelated entities to be related in bulk to the source reporting entity, while preventing duplicate relationships.

