<?php
session_set_cookie_params(['httponly'=>true, 'samesite'=>'Lax', 'secure'=>!empty($_SERVER['HTTPS']) && $_SERVER['HTTPS'] !== 'off']);
session_start();
header('Content-Type: application/json; charset=utf-8');
// The frontend uses a same-origin relative API URL, so CORS is not required.
header('Cache-Control: no-store');
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(204); exit; }

require_once __DIR__ . '/../config/database.php';

function respond($success, $message, $data = null, $errors = null, $code = 200) {
    http_response_code($code);
    echo json_encode(['success'=>$success, 'message'=>$message, 'data'=>$data, 'errors'=>$errors]);
    exit;
}
function body() {
    $data = json_decode(file_get_contents('php://input'), true);
    return is_array($data) ? $data : [];
}
function needLogin() {
    if (empty($_SESSION['user'])) respond(false, 'Please log in.', null, ['auth'=>'Login required'], 401);
    global $pdo;
    $user = getOne($pdo, "SELECT auth_id,email,user_role AS role,freelancer_id,client_id,staff_id FROM auth_account WHERE auth_id=?", [$_SESSION['user']['auth_id']]);
    if (!$user || !activeAccount($pdo, $user)) {
        unset($_SESSION['user']);
        respond(false, 'Account is unavailable.', null, null, 403);
    }
    return $user;
}
function activeAccount($pdo, $user) {
    if ($user['role'] === 'Client') {
        $row = getOne($pdo, "SELECT account_status FROM client WHERE client_id=?", [$user['client_id']]);
    } elseif ($user['role'] === 'Freelancer') {
        $row = getOne($pdo, "SELECT account_status FROM freelancer WHERE freelancer_id=?", [$user['freelancer_id']]);
    } else {
        $row = getOne($pdo, "SELECT staff_role FROM staff_member WHERE staff_id=?", [$user['staff_id']]);
        return $row && $row['staff_role'] === $user['role'];
    }
    return $row && $row['account_status'] === 'Active';
}
function needRole($roles) {
    $u = needLogin();
    if (!in_array($u['role'], (array)$roles, true)) respond(false, 'You are not allowed to do this.', null, ['role'=>'Permission denied'], 403);
    return $u;
}
function csrfCheck() {
    $token = $_SERVER['HTTP_X_CSRF_TOKEN'] ?? '';
    if (!$token || empty($_SESSION['csrf']) || !hash_equals($_SESSION['csrf'], $token))
        respond(false, 'Security token is missing or invalid.', null, ['csrf'=>'Refresh the page and try again'], 403);
}
function cleanText($value, $max, $field) {
    $value = trim((string)$value);
    $length = function_exists('mb_strlen') ? mb_strlen($value, 'UTF-8') : strlen($value);
    if ($value === '' || $length > $max) respond(false, 'Please check the form.', null, [$field=>"Required, maximum {$max} characters"], 422);
    return $value;
}
function idValue($value, $field) {
    if (filter_var($value, FILTER_VALIDATE_INT) === false || (int)$value < 1) respond(false, 'Invalid ID.', null, [$field=>'A positive number is required'], 422);
    return (int)$value;
}
function moneyValue($value) {
    if (!is_scalar($value) || !preg_match('/^\d{1,10}(\.\d{1,2})?$/', (string)$value) || (float)$value <= 0)
        respond(false,'Enter a positive LKR amount with up to two decimal places.',null,null,422);
    return (string)$value;
}
function runOut($pdo, $sql, $params, $outName) {
    $stmt = $pdo->prepare($sql);
    $stmt->execute(array_values($params));
    do { $stmt->fetchAll(); } while ($stmt->nextRowset());
    $stmt->closeCursor();
    $result = $pdo->query("SELECT " . $outName . " AS new_id")->fetch();
    return (int)$result['new_id'];
}
function getOne($pdo, $sql, $params=[]) {
    $s=$pdo->prepare($sql); $s->execute($params); return $s->fetch();
}
function getAll($pdo, $sql, $params=[]) {
    $s=$pdo->prepare($sql); $s->execute($params); return $s->fetchAll();
}

$method = $_SERVER['REQUEST_METHOD'];
$path = trim(parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH), '/');
$parts = explode('/', $path);
$resource = $_GET['route'] ?? end($parts);
$input = body();

try {
    if ($method === 'GET' && $resource === 'health') {
        $db = $pdo->query('SELECT DATABASE() AS database_name, VERSION() AS mysql_version')->fetch();
        respond(true, 'Backend and database connection are working.', ['php_version'=>PHP_VERSION, 'database'=>$db]);
    }

    if ($method === 'GET' && $resource === 'csrf') {
        if (empty($_SESSION['csrf'])) $_SESSION['csrf'] = bin2hex(random_bytes(32));
        respond(true, 'Security token ready.', ['csrf'=>$_SESSION['csrf']]);
    }

    if ($resource === 'register' && $method === 'POST') {
        csrfCheck();
        $type = $input['type'] ?? '';
        $email = filter_var($input['email'] ?? '', FILTER_VALIDATE_EMAIL);
        $phone = cleanText($input['phone'] ?? '',20,'phone');
        $password = $input['password'] ?? '';
        if (!$email || strlen($password)<8) respond(false,'Check registration details.',null,['email'=>'Valid email required','password'=>'Use at least 8 characters'],422);
        if (!in_array($input['role'] ?? '', ['Client','Freelancer'], true)) respond(false,'Invalid account role.',null,null,422);
        if (($input['role'] ?? '') === 'Freelancer') {
            $name=cleanText($input['name']??'',60,'name');
            $pdo->beginTransaction();
            $s=$pdo->prepare("INSERT INTO freelancer(display_name,email,phone,bio) VALUES(?,?,?,?)");
            $s->execute([$name,$email,$phone,substr(trim($input['bio']??''),0,500)]);
            $id=(int)$pdo->lastInsertId(); $role='Freelancer'; $link='freelancer_id';
        } else {
            if (!in_array($type,['Individual','Organization'],true)) respond(false,'Select a client type.',null,['type'=>'Invalid client type'],422);
            $name=cleanText($input['name']??'',120,'name');
            $contact=$type==='Organization' ? cleanText($input['contact_name']??'',100,'contact_name') : null;
            if ($type==='Individual') $name=cleanText($name,100,'name');
            $pdo->beginTransaction();
            $s=$pdo->prepare("INSERT INTO client(email,phone,client_type) VALUES(?,?,?)");
            $s->execute([$email,$phone,$type]);
            $id=(int)$pdo->lastInsertId();
            if ($type==='Individual') {
                $s=$pdo->prepare("INSERT INTO individual_client(client_id,full_name) VALUES(?,?)");
                $s->execute([$id,$name]);
            } else {
                $s=$pdo->prepare("INSERT INTO organization_client(client_id,registered_name,contact_name) VALUES(?,?,?)");
                $s->execute([$id,$name,$contact]);
            }
            $role='Client'; $link='client_id';
        }
        $hash=password_hash($password,PASSWORD_DEFAULT);
        $s=$pdo->prepare("INSERT INTO auth_account(email,password_hash,user_role,$link) VALUES(?,?,?,?)");
        $s->execute([$email,$hash,$role,$id]);
        $pdo->commit();
        respond(true,'Account created. You can now log in.',['role'=>$role],null,201);
    }

    if ($resource === 'login' && $method === 'POST') {
        csrfCheck();
        $email=filter_var($input['email']??'',FILTER_VALIDATE_EMAIL);
        $s=$pdo->prepare("SELECT auth_id,email,password_hash,user_role AS role,freelancer_id,client_id,staff_id FROM auth_account WHERE email=?");
        $s->execute([$email ?: '']); $account=$s->fetch();
        if (!$account || !password_verify($input['password']??'', $account['password_hash']))
            respond(false,'Email or password is incorrect.',null,['login'=>'Invalid credentials'],401);
        if (!activeAccount($pdo, $account)) respond(false,'Account is not active.',null,null,403);
        session_regenerate_id(true);
        unset($account['password_hash']);
        $_SESSION['user']=$account;
        $_SESSION['csrf']=bin2hex(random_bytes(32));
        respond(true,'Logged in.',['user'=>$account,'csrf'=>$_SESSION['csrf']]);
    }

    if ($resource === 'logout' && $method === 'POST') {
        csrfCheck(); $_SESSION=[]; session_destroy(); respond(true,'Logged out.');
    }

    if ($resource === 'me' && $method === 'GET') {
        $u=needLogin(); respond(true,'Current account.',['user'=>$u,'csrf'=>$_SESSION['csrf']??null]);
    }

    if ($resource === 'services' && $method === 'GET')
        respond(true,'AI services.',getAll($pdo,"SELECT service_id,service_name,description FROM ai_service ORDER BY service_name"));
    if ($resource === 'skills' && $method === 'GET')
        respond(true,'AI skills.',getAll($pdo,"SELECT skill_id,skill_name FROM ai_skill ORDER BY skill_name"));

    if ($resource === 'projects' && $method === 'GET') {
        $status='Open'; $search='%'.($_GET['q']??'').'%';
        $rows=getAll($pdo,"SELECT p.project_id,p.title,p.brief,p.budget,p.deadline,p.status,s.service_name,
            c.client_type,COALESCE(i.full_name,o.registered_name) client_name,
            (SELECT GROUP_CONCAT(k.skill_name ORDER BY k.skill_name SEPARATOR ', ')
             FROM project_skill ps JOIN ai_skill k ON k.skill_id=ps.skill_id WHERE ps.project_id=p.project_id) required_skills
            FROM project p JOIN ai_service s ON s.service_id=p.service_id JOIN client c ON c.client_id=p.client_id
            LEFT JOIN individual_client i ON i.client_id=c.client_id LEFT JOIN organization_client o ON o.client_id=c.client_id
            WHERE p.status='Open' AND (p.title LIKE ? OR p.brief LIKE ? OR EXISTS (SELECT 1 FROM project_skill ps JOIN ai_skill k ON k.skill_id=ps.skill_id WHERE ps.project_id=p.project_id AND k.skill_name LIKE ?)) ORDER BY p.published_on DESC",
            [$search,$search,$search]);
        respond(true,'Projects retrieved.',$rows);
    }

    if ($resource === 'projects' && $method === 'POST') {
        $u=needRole('Client'); csrfCheck();
        $clientId=(int)$u['client_id'];
        $skills=$input['skill_ids']??[]; $reqs=$input['requirements']??[];
        if (!is_array($skills)||!count($skills)||!is_array($reqs)||!count($reqs)) respond(false,'Add at least one skill and one requirement.',null,['requirements'=>'Both lists are required'],422);
        if(count($skills)>30 || count($reqs)>30) respond(false,'Maximum 30 skills and requirements.',null,null,422);
        $skillString=implode(',',array_unique(array_map(fn($x)=>idValue($x,'skill_ids'),$skills)));
         $reqString=implode('|',array_map(fn($x)=>cleanText($x,300,'requirements'),$reqs));
        foreach($reqs as $req) if(strpos($req,'|')!==false) respond(false,'Requirements cannot contain the pipe character.',null,null,422);
        if(strlen($skillString)>255) respond(false,'Too many skill IDs.',null,null,422);
        $deadline=$input['deadline']??'';
        $date=is_string($deadline)?DateTime::createFromFormat('!Y-m-d',$deadline):false;
        if (!$date || $date->format('Y-m-d')!==$deadline || $deadline<=date('Y-m-d')) respond(false,'Choose a future deadline.',null,null,422);
        $newId=runOut($pdo,"CALL sp_register_project(?,?,?,?,?,?,?, ?,@new_id)",[
            1=>$clientId,2=>idValue($input['service_id']??null,'service_id'),
            3=>cleanText($input['title']??'',120,'title'),
            4=>cleanText($input['brief']??'',1000,'brief'),
            5=>moneyValue($input['budget']??0),6=>$deadline,
            7=>$skillString,8=>$reqString
        ],'@new_id');
        respond(true,'Project published.',['project_id'=>$newId],null,201);
    }

    if ($resource === 'project' && $method === 'GET') {
        $id=idValue($_GET['id']??null,'id');
        $project=getOne($pdo,"SELECT p.*,s.service_name,c.client_id,COALESCE(i.full_name,o.registered_name) client_name
            FROM project p JOIN ai_service s ON s.service_id=p.service_id JOIN client c ON c.client_id=p.client_id
            LEFT JOIN individual_client i ON i.client_id=c.client_id LEFT JOIN organization_client o ON o.client_id=c.client_id WHERE p.project_id=?",[$id]);
        if (!$project) respond(false,'Project not found.',null,null,404);
        if ($project['status'] !== 'Open') {
            $u=needLogin();
            if ($u['role']==='Client' && $u['client_id']!=$project['client_id']) respond(false,'Project not found.',null,null,404);
            if ($u['role']==='Freelancer' && !getOne($pdo,'SELECT proposal_id FROM proposal WHERE project_id=? AND freelancer_id=?',[$id,$u['freelancer_id']])) respond(false,'Project not found.',null,null,404);
        }
        $project['skills']=getAll($pdo,"SELECT k.skill_id,k.skill_name FROM project_skill ps JOIN ai_skill k ON k.skill_id=ps.skill_id WHERE ps.project_id=?",[$id]);
        $project['requirements']=getAll($pdo,"SELECT item_no,description FROM requirement WHERE project_id=? ORDER BY item_no",[$id]);
        respond(true,'Project details.',$project);
    }

    if ($resource === 'proposals' && $method === 'POST') {
        $u=needRole('Freelancer'); csrfCheck();
        $pid=idValue($input['project_id']??null,'project_id');
        $id=runOut($pdo,"CALL sp_submit_proposal(?,?,?,?,?,@new_id)",[
            1=>$pid,2=>(int)$u['freelancer_id'],3=>moneyValue($input['quote']??0),
            4=>idValue($input['delivery_days']??null,'delivery_days'),
            5=>cleanText($input['approach']??'',600,'approach')
        ],'@new_id');
        respond(true,'Proposal submitted.',['proposal_id'=>$id],null,201);
    }

    if ($resource === 'proposals' && $method === 'GET') {
        $u=needLogin();
        if ($u['role']==='Freelancer') $rows=getAll($pdo,"SELECT pr.*,p.title,p.status project_status FROM proposal pr JOIN project p ON p.project_id=pr.project_id WHERE pr.freelancer_id=? ORDER BY pr.submitted_on DESC",[$u['freelancer_id']]);
        elseif ($u['role']==='Client') $rows=getAll($pdo,"SELECT pr.*,p.title,f.display_name FROM proposal pr JOIN project p ON p.project_id=pr.project_id JOIN freelancer f ON f.freelancer_id=pr.freelancer_id WHERE p.client_id=? ORDER BY pr.submitted_on DESC",[$u['client_id']]);
        else $rows=getAll($pdo,"SELECT pr.*,p.title,f.display_name FROM proposal pr JOIN project p ON p.project_id=pr.project_id JOIN freelancer f ON f.freelancer_id=pr.freelancer_id ORDER BY pr.submitted_on DESC");
        respond(true,'Proposals.',$rows);
    }

    if ($resource === 'accept-proposal' && $method === 'POST') {
        $u=needRole('Client'); csrfCheck();
        $id=idValue($input['proposal_id']??null,'proposal_id');
        $s=$pdo->prepare("CALL sp_accept_proposal(?,?)"); $s->execute([(int)$u['client_id'],$id]);
        do {$s->fetchAll();} while($s->nextRowset()); $s->closeCursor();
        respond(true,'Proposal accepted. An assignment has been created.');
    }

    if ($resource === 'assignments' && $method === 'GET') {
        $u=needLogin();
        $sql="SELECT a.assignment_id,a.accepted_on,a.completed_on,pj.project_id,pj.title,pj.status,pr.quote,pr.freelancer_id,f.display_name,
              fn_assignment_balance(a.assignment_id) balance_lkr
              FROM assignment a JOIN proposal pr ON pr.proposal_id=a.proposal_id JOIN project pj ON pj.project_id=pr.project_id
              JOIN freelancer f ON f.freelancer_id=pr.freelancer_id";
        if($u['role']==='Client') {$sql.=" WHERE pj.client_id=?";$rows=getAll($pdo,$sql,[$u['client_id']]);}
        elseif($u['role']==='Freelancer') {$sql.=" WHERE pr.freelancer_id=?";$rows=getAll($pdo,$sql,[$u['freelancer_id']]);}
        else $rows=getAll($pdo,$sql);
        respond(true,'Assignments.',$rows);
    }

    if ($resource === 'complete-assignment' && $method === 'POST') {
        $u=needRole('Client'); csrfCheck();
        $id=idValue($input['assignment_id']??null,'assignment_id');
        $row=getOne($pdo,"SELECT a.assignment_id,pj.client_id,pr.freelancer_id FROM assignment a JOIN proposal pr ON pr.proposal_id=a.proposal_id JOIN project pj ON pj.project_id=pr.project_id WHERE a.assignment_id=?",[$id]);
        if(!$row || ($u['role']==='Client' && $row['client_id']!=$u['client_id']) || ($u['role']==='Freelancer' && $row['freelancer_id']!=$u['freelancer_id'])) respond(false,'Assignment not found or not yours.',null,null,403);
        $s=$pdo->prepare("CALL sp_complete_assignment(?)");$s->execute([$id]);do{$s->fetchAll();}while($s->nextRowset());$s->closeCursor();
        respond(true,'Assignment completed.');
    }

    if ($resource === 'payments' && $method === 'GET') {
        $u=needLogin();
        $sql="SELECT py.*,a.assignment_id,pj.title,pr.quote FROM payment py JOIN assignment a ON a.assignment_id=py.assignment_id JOIN proposal pr ON pr.proposal_id=a.proposal_id JOIN project pj ON pj.project_id=pr.project_id";
        if($u['role']==='Client') {$sql.=" WHERE pj.client_id=?";$rows=getAll($pdo,$sql,[$u['client_id']]);}
        elseif($u['role']==='Freelancer') {$sql.=" WHERE pr.freelancer_id=?";$rows=getAll($pdo,$sql,[$u['freelancer_id']]);}
        else $rows=getAll($pdo,$sql);
        respond(true,'Payments.',$rows);
    }

    if ($resource === 'payments' && $method === 'POST') {
        $u=needRole('Client');csrfCheck();
        $aid=idValue($input['assignment_id']??null,'assignment_id');
        $owner=getOne($pdo,"SELECT pj.client_id FROM assignment a JOIN proposal pr ON pr.proposal_id=a.proposal_id JOIN project pj ON pj.project_id=pr.project_id WHERE a.assignment_id=?",[$aid]);
        if(!$owner || $owner['client_id']!=$u['client_id']) respond(false,'Assignment not found.',null,null,403);
        $methods=['Bank Transfer','Credit Card','Debit Card','Online Wallet'];
        if(!in_array($input['method']??'', $methods,true)) respond(false,'Invalid payment method.',null,['method'=>'Choose a listed method'],422);
        $id=runOut($pdo,"CALL sp_record_payment(?,?,?,'Successful',@new_id)",[
            1=>$aid,2=>moneyValue($input['amount']??0),3=>$input['method']
        ],'@new_id');
        respond(true,'Payment recorded.',['payment_id'=>$id],null,201);
    }

    if ($resource === 'reviews' && $method === 'GET') {
        $u=needLogin();
        $sql="SELECT r.*,pj.title FROM review r JOIN assignment a ON a.assignment_id=r.assignment_id JOIN proposal pr ON pr.proposal_id=a.proposal_id JOIN project pj ON pj.project_id=pr.project_id";
        if($u['role']==='Client') {$sql.=" WHERE pj.client_id=?";$rows=getAll($pdo,$sql,[$u['client_id']]);}
        elseif($u['role']==='Freelancer') {$sql.=" WHERE pr.freelancer_id=?";$rows=getAll($pdo,$sql,[$u['freelancer_id']]);}
        else $rows=getAll($pdo,$sql);
        respond(true,'Reviews.',$rows);
    }

    if ($resource === 'reviews' && $method === 'POST') {
        $u=needRole(['Client','Freelancer']);csrfCheck();
        $aid=idValue($input['assignment_id']??null,'assignment_id');
        $assignment=getOne($pdo,"SELECT a.assignment_id,pj.client_id,pr.freelancer_id FROM assignment a JOIN proposal pr ON pr.proposal_id=a.proposal_id JOIN project pj ON pj.project_id=pr.project_id WHERE a.assignment_id=? AND a.completed_on IS NOT NULL",[$aid]);
        if(!$assignment || ($u['role']==='Client' && $assignment['client_id']!=$u['client_id']) || ($u['role']==='Freelancer' && $assignment['freelancer_id']!=$u['freelancer_id'])) respond(false,'Completed assignment not found.',null,null,403);
        $direction=$u['role']==='Client'?'Client to Freelancer':'Freelancer to Client';
        $rating=(int)($input['rating']??0);
        if($rating<1||$rating>5) respond(false,'Rating must be from 1 to 5.',null,['rating'=>'Use 1 to 5'],422);
        $s=$pdo->prepare("INSERT INTO review(assignment_id,direction,rating,comment) VALUES(?,?,?,?)");
        $s->execute([$aid,$direction,$rating,substr(trim($input['comment']??''),0,400)]);
        respond(true,'Review added.',null,null,201);
    }

    if ($resource === 'complaints' && $method === 'GET') {
        $u=needLogin();
        $sql="SELECT c.*,pj.title FROM complaint c JOIN assignment a ON a.assignment_id=c.assignment_id JOIN proposal pr ON pr.proposal_id=a.proposal_id JOIN project pj ON pj.project_id=pr.project_id";
        if($u['role']==='Client') {$sql.=" WHERE pj.client_id=?";$rows=getAll($pdo,$sql,[$u['client_id']]);}
        elseif($u['role']==='Freelancer') {$sql.=" WHERE pr.freelancer_id=?";$rows=getAll($pdo,$sql,[$u['freelancer_id']]);}
        else $rows=getAll($pdo,$sql);
        respond(true,'Complaints.',$rows);
    }

    if ($resource === 'complaints' && $method === 'POST') {
        $u=needRole(['Client','Freelancer']);csrfCheck();
        $aid=idValue($input['assignment_id']??null,'assignment_id');
        $row=getOne($pdo,"SELECT pj.client_id,pr.freelancer_id FROM assignment a JOIN proposal pr ON pr.proposal_id=a.proposal_id JOIN project pj ON pj.project_id=pr.project_id WHERE a.assignment_id=?",[$aid]);
        if(!$row || ($u['role']==='Client'&&$row['client_id']!=$u['client_id']) || ($u['role']==='Freelancer'&&$row['freelancer_id']!=$u['freelancer_id'])) respond(false,'Assignment not found.',null,null,403);
        $s=$pdo->prepare("INSERT INTO complaint(assignment_id,raised_by_role,details) VALUES(?,?,?)");
        $s->execute([$aid,$u['role'],cleanText($input['details']??'',500,'details')]);
        respond(true,'Complaint submitted.',null,null,201);
    }

    if ($resource === 'handle-complaint' && $method === 'POST') {
        $u=needRole('Administrator');csrfCheck();
        $id=idValue($input['complaint_id']??null,'complaint_id');
        $status=$input['status']??'';
        if(!in_array($status,['Open','Under review','Resolved','Rejected'],true)) respond(false,'Invalid status.',null,null,422);
        $s=$pdo->prepare("CALL sp_handle_complaint(?,?,?)");$s->execute([$id,$u['staff_id'],$status]);do{$s->fetchAll();}while($s->nextRowset());$s->closeCursor();
        respond(true,'Complaint updated.');
    }

    if ($resource === 'skills' && $method === 'POST') {
        needRole('Administrator');csrfCheck();
        $s=$pdo->prepare("INSERT INTO ai_skill(skill_name) VALUES(?)");$s->execute([cleanText($input['skill_name']??'',60,'skill_name')]);
        respond(true,'Skill added.',['skill_id'=>$pdo->lastInsertId()],null,201);
    }
    if ($resource === 'services' && $method === 'POST') {
        needRole('Administrator');csrfCheck();
        $s=$pdo->prepare("INSERT INTO ai_service(service_name,description) VALUES(?,?)");
        $s->execute([cleanText($input['service_name']??'',80,'service_name'),substr(trim($input['description']??''),0,300)]);
        respond(true,'Service added.',['service_id'=>$pdo->lastInsertId()],null,201);
    }

    if ($resource === 'freelancers' && $method === 'GET') {
        $q='%'.($_GET['q']??'').'%';
        respond(true,'Freelancers.',getAll($pdo,"SELECT f.freelancer_id,f.display_name,f.bio,f.account_status,fn_freelancer_avg_rating(f.freelancer_id) avg_rating,
            GROUP_CONCAT(DISTINCT sk.skill_name ORDER BY sk.skill_name SEPARATOR ', ') skills
            FROM freelancer f LEFT JOIN freelancer_skill fs ON fs.freelancer_id=f.freelancer_id LEFT JOIN ai_skill sk ON sk.skill_id=fs.skill_id
            WHERE f.account_status='Active' AND (f.display_name LIKE ? OR f.bio LIKE ? OR EXISTS (SELECT 1 FROM freelancer_skill fs2 JOIN ai_skill sk2 ON sk2.skill_id=fs2.skill_id WHERE fs2.freelancer_id=f.freelancer_id AND sk2.skill_name LIKE ?)) GROUP BY f.freelancer_id ORDER BY avg_rating DESC,f.display_name",[$q,$q,$q]));
    }

    if ($resource === 'my-projects' && $method === 'GET') {
        $u=needRole('Client');
        respond(true,'Your projects.',getAll($pdo,"SELECT project_id,title,budget,deadline,status FROM project WHERE client_id=? ORDER BY project_id DESC",[$u['client_id']]));
    }
    if ($resource === 'matches' && $method === 'GET') {
        $u=needRole('Client');
        $id=idValue($_GET['id']??null,'id');
        if(!getOne($pdo,'SELECT project_id FROM project WHERE project_id=? AND client_id=?',[$id,$u['client_id']])) respond(false,'Project not found.',null,null,404);
        $s=$pdo->prepare('CALL sp_find_freelancers_for_project(?)');
        $s->execute([$id]); $rows=$s->fetchAll(); $s->closeCursor();
        respond(true,'Skill-based matches.',$rows);
    }
    if ($resource === 'my-skills' && $method === 'GET') {
        $u=needRole('Freelancer');
        respond(true,'Your skills.',getAll($pdo,'SELECT fs.skill_id,k.skill_name,fs.proficiency_level FROM freelancer_skill fs JOIN ai_skill k ON k.skill_id=fs.skill_id WHERE freelancer_id=?',[$u['freelancer_id']]));
    }
    if ($resource === 'my-skills' && $method === 'POST') {
        $u=needRole('Freelancer'); csrfCheck();
        $id=idValue($input['skill_id']??null,'skill_id');
        $level=$input['proficiency_level']??'';
        if (!in_array($level,['Beginner','Intermediate','Advanced','Expert'],true)) respond(false,'Invalid proficiency level.',null,null,422);
        $s=$pdo->prepare('INSERT INTO freelancer_skill(freelancer_id,skill_id,proficiency_level) VALUES(?,?,?) ON DUPLICATE KEY UPDATE proficiency_level=VALUES(proficiency_level)');
        $s->execute([$u['freelancer_id'],$id,$level]);
        respond(true,'Skill saved.');
    }
    if ($resource === 'profile' && $method === 'GET') {
        $u=needLogin();
        if($u['role']==='Freelancer') $row=getOne($pdo,"SELECT * FROM freelancer WHERE freelancer_id=?",[$u['freelancer_id']]);
        elseif($u['role']==='Client') $row=getOne($pdo,"SELECT c.*,i.full_name,o.registered_name,o.contact_name FROM client c LEFT JOIN individual_client i ON i.client_id=c.client_id LEFT JOIN organization_client o ON o.client_id=c.client_id WHERE c.client_id=?",[$u['client_id']]);
        else $row=getOne($pdo,"SELECT staff_id,name,email,staff_role FROM staff_member WHERE staff_id=?",[$u['staff_id']]);
        respond(true,'Profile.',$row);
    }

    if ($resource === 'reports' && $method === 'GET') {
        $u=needRole(['Manager','Administrator']);
        $data=[
            'projects'=>getOne($pdo,"SELECT COUNT(*) total, SUM(status='Open') open_count, SUM(status='In progress') active_count, SUM(status='Completed') completed_count FROM project"),
            'freelancers'=>getOne($pdo,"SELECT COUNT(*) total FROM freelancer"),
            'clients'=>getOne($pdo,"SELECT COUNT(*) total FROM client"),
            'payments'=>getOne($pdo,"SELECT COALESCE(SUM(amount),0) gross,COALESCE(SUM(fee),0) platform_revenue FROM payment WHERE status='Successful'"),
            'monthly_revenue'=>getAll($pdo,"SELECT * FROM vw_monthly_revenue ORDER BY revenue_month")
        ];
        respond(true,'Platform reports.',$data);
    }

    if ($resource === 'admin-data' && $method === 'GET') {
        needRole('Administrator');
        respond(true,'Administration data.',[
            'freelancers'=>getAll($pdo,"SELECT freelancer_id,display_name,email,account_status FROM freelancer ORDER BY display_name"),
            'clients'=>getAll($pdo,"SELECT client_id,email,client_type,account_status FROM client ORDER BY email"),
            'complaints'=>getAll($pdo,"SELECT complaint_id,assignment_id,staff_id,raised_by_role,details,status FROM complaint ORDER BY opened_on DESC")
        ]);
    }

    if ($resource === 'account-status' && $method === 'PUT') {
        needRole('Administrator');csrfCheck();
        $kind=$input['kind']??''; $id=idValue($input['id']??null,'id'); $status=$input['status']??'';
        if(!in_array($status,['Active','Suspended','Closed'],true)) respond(false,'Invalid account status.',null,null,422);
        if($kind==='freelancer') $s=$pdo->prepare("UPDATE freelancer SET account_status=? WHERE freelancer_id=?");
        elseif($kind==='client') $s=$pdo->prepare("UPDATE client SET account_status=? WHERE client_id=?");
        else respond(false,'Invalid account type.',null,null,422);
        $s->execute([$status,$id]); respond(true,'Account status updated.');
    }

    respond(false,'Endpoint not found.',null,null,404);
} catch (Throwable $e) {
    if (isset($pdo) && $pdo->inTransaction()) $pdo->rollBack();
    $debug = isset($config) && !empty($config['debug']);
    $msg = $e instanceof PDOException ? 'The database rejected the request. Check the database schema, stored procedures, and submitted values.' : 'The server could not complete the request.';
    if ($e instanceof PDOException && in_array((string)$e->getCode(), ['45000','23000','22001','22003','22007'], true)) {
        $rule = (string)$e->getCode()==='45000' ? ($e->errorInfo[2] ?? 'Business rule rejected the request.') : 'Invalid or duplicate data. Check the submitted values.';
        respond(false,$rule,null,null,422);
    }
    $details = $debug ? $e->getMessage() : $msg;
    respond(false,$msg,null,['request'=>$details],500);
}
