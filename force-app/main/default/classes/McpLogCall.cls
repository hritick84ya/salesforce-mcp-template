/**
 * MCP tool log_call (write). Records a completed call as a Task on an account, contact,
 * opportunity or lead. The server description tells the AI to confirm with the user first.
 */
public with sharing class McpLogCall {
    public class Request {
        @InvocableVariable(label='Record Id' description='Id of the account, contact, opportunity or lead the call was with.' required=true)
        public String recordId;

        @InvocableVariable(label='Subject' description='Short subject, for example "Renewal check-in". Max 255 characters.' required=true)
        public String subject;

        @InvocableVariable(label='Notes' description='What was discussed and agreed. Max 4000 characters.')
        public String notes;

        @InvocableVariable(label='Call date' description='Date of the call, YYYY-MM-DD. Default today.')
        public Date callDate;
    }

    public class Result {
        @InvocableVariable(label='OK' description='True when the call was logged.')
        public Boolean ok = false;

        @InvocableVariable(label='Task Id' description='Id of the Task created.')
        public String taskId;

        @InvocableVariable(label='Message' description='What happened and what to do next.')
        public String message;
    }

    @InvocableMethod(
        label='Log Call'
        description='Logs a completed call as a Task on an account, contact, opportunity or lead. Confirm the details with the user before calling.'
    )
    public static List<Result> logCall(List<Request> requests) {
        List<Result> results = new List<Result>();
        for (Request req : requests) {
            results.add(logOne(req));
        }
        return results;
    }

    private static Result logOne(Request req) {
        Result r = new Result();
        Id recordId = McpToolSupport.toId(req.recordId);
        String subject = McpToolSupport.clean(req.subject, 255);
        if (recordId == null) {
            r.message = 'That is not a valid record Id. Use an Id from search_accounts or get_account_brief.';
            return r;
        }
        if (String.isBlank(subject)) {
            r.message = 'A subject is required. Ask the user for a short subject for the call.';
            return r;
        }
        Schema.SObjectType kind = recordId.getSobjectType();
        Task t = new Task(
            Subject = subject,
            Description = McpToolSupport.clean(req.notes, 4000),
            ActivityDate = req.callDate == null ? Date.today() : req.callDate,
            Status = 'Completed',
            TaskSubtype = 'Call',
            OwnerId = UserInfo.getUserId()
        );
        if (kind == Contact.SObjectType || kind == Lead.SObjectType) {
            t.WhoId = recordId;
        } else if (kind == Account.SObjectType || kind == Opportunity.SObjectType) {
            t.WhatId = recordId;
        } else {
            r.message = 'Calls can be logged on an account, contact, opportunity or lead only.';
            return r;
        }
        try {
            insert as user t;
            r.ok = true;
            r.taskId = t.Id;
            r.message = 'Call logged: "' + subject + '" on ' + McpToolSupport.day(t.ActivityDate) + '.';
        } catch (Exception e) {
            r.message = McpToolSupport.friendly(e);
        }
        return r;
    }
}
