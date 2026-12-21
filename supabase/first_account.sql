-- 보건 선생님 첫 계정 만들기
-- 20261218000000_init.sql 을 실행한 다음, 아래 비밀번호를 바꿔서 SQL Editor 에서 실행하세요.
-- 앱의 "선생님 로그인"에서 아이디 Health_Teacher 와 이 비밀번호로 로그인해요.
select public._create_user('health_teacher', '여기에-비밀번호-8자-이상', 'nurse', '보건 선생님');
