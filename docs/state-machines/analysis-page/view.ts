export const title = "Analysis page: one selected answer";
export const state = (v) => ({ no_log: "Choose a log", empty: "Ask a question", running: "Answer streaming", answered: "Read the answer", stopped: "Question stopped" }[v.phase]);
export const step = (action) => action === "Snapshot" ? "select or reload from the database" : "text arrives [for the selected running question]";
