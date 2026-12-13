/**
 * Shared helpers for MCP tools. The conventions every tool in this template follows:
 *
 *  1. Never throw to the client. Return ok=false with a message that tells the AI what to do
 *     next ("call search_accounts first", "ask the user for ..."). An exception becomes a
 *     generic error the model cannot recover from.
 *  2. Return compact text an AI reads well, plus the Ids it needs for the next call. Do not
 *     return raw records: they waste the model's context and hide what matters.
 *  3. Run as the signed-in user (with sharing, USER_MODE). An MCP client must never see more
 *     than the person using it could see in Salesforce.
 *  4. Bound everything: inputs are trimmed and clipped, result sizes are capped.
 */
public with sharing class McpToolSupport {
    public static final Integer MAX_TEXT = 6000;

    /** A friendly, actionable message for an exception. */
    public static String friendly(Exception e) {
        if (e instanceof QueryException && e.getMessage().containsIgnoreCase('access')) {
            return 'You do not have access to some of this data in Salesforce. Ask your admin, or try a narrower request.';
        }
        if (e instanceof System.NoAccessException || e instanceof System.SecurityException) {
            return 'You do not have permission for this in Salesforce. Ask your admin for access.';
        }
        if (e instanceof DmlException) {
            return 'Salesforce rejected the change: ' + ((DmlException) e).getDmlMessage(0);
        }
        return 'Something went wrong in Salesforce: ' + e.getMessage().left(200);
    }

    /** Parses an Id; null when the text is not a valid Id. */
    public static Id toId(String value) {
        if (String.isBlank(value)) {
            return null;
        }
        try {
            return Id.valueOf(value.trim());
        } catch (Exception e) {
            return null;
        }
    }

    public static String clean(String value, Integer maxLength) {
        return value == null ? '' : value.trim().left(maxLength);
    }

    public static String clip(String value) {
        if (value == null || value.length() <= MAX_TEXT) {
            return value;
        }
        return value.left(MAX_TEXT) + '\n… (truncated)';
    }

    public static String money(Decimal amount) {
        if (amount == null) {
            return '-';
        }
        return '$' + amount.setScale(0).format();
    }

    public static String day(Date d) {
        return d == null ? '-' : Datetime.newInstanceGmt(d, Time.newInstance(12, 0, 0, 0)).formatGmt('d MMM yyyy');
    }

    public static String orDash(String value) {
        return String.isBlank(value) ? '-' : value;
    }

    public static String joinNonBlank(List<String> parts, String separator) {
        List<String> kept = new List<String>();
        for (String part : parts) {
            if (String.isNotBlank(part)) {
                kept.add(part);
            }
        }
        return String.join(kept, separator);
    }

    /** Escapes LIKE wildcards in user text. */
    public static String likeEscape(String value) {
        return String.escapeSingleQuotes(value).replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_');
    }
}
