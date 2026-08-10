import { Redirect, Route, Switch } from "wouter";
import TaskPage from "./pages/task-page";

export default function App() {
  return (
    <Switch>
      <Route path="/task" component={TaskPage} />
      <Route>
        <Redirect to="/task" />
      </Route>
    </Switch>
  );
}
