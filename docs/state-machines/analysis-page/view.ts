export const title = "Analysis page: one selected answer";
export const state = (v) => ({ no_log: "Choose a log", empty: "Ask a question", running: "Answer streaming", answered: "Read the answer", stopped: "Question stopped" }[v.phase]);
export const step = (action) => ({ Snapshot: "select or reload", Delta: "text arrives", SelectTab: "change answer tab", OpenInspector: "inspect recorded rows", CloseInspector: "close inspector" }[action]);
