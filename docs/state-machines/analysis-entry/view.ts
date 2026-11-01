export const title = "Read-only encounter Analysis dock";
export const state = (v: any) => ({ closed: "Panel closed", empty: "Choose a saved question", running: "Question running", answered: "Answer preview", stopped: "Question stopped" }[v.phase]);
export const step = (action: string) => action === "Snapshot" ? "navigate, reload or receive saved update" : "receive text for the selected running question";
